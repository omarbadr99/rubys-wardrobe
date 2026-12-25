import { createClient, type SupabaseClient } from '@supabase/supabase-js'
import type { CustomCategory, Kind, Look, Lookbook, Piece, Settings, Snapshot } from '../lib/types'
import { DEFAULT_ALL_LOOKS } from '../lib/types'
import { todayKey } from '../lib/dates'
import type { LookDraft, NewPiece, PiecePatch, Repo } from './repo'

const url = import.meta.env.VITE_SUPABASE_URL as string | undefined
const key = import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined

export const supabaseConfigured = !!url && !!key
export const supabase: SupabaseClient | null = supabaseConfigured
  ? createClient(url!, key!, { auth: { persistSession: true, autoRefreshToken: true } })
  : null

const BUCKET = 'pieces'
const LINK_SECONDS = 60 * 60 * 24 * 7

type Row = Record<string, any>

const toPiece = (r: Row): Piece => ({
  id: r.id, kind: r.kind, categoryName: r.category_name ?? '', isWishlist: !!r.is_wishlist,
  brand: r.brand ?? '', r: r.r, g: r.g, b: r.b, imagePath: r.image_path, thumbPath: r.thumb_path,
  createdAt: r.created_at,
})

const toLook = (r: Row): Look => ({
  id: r.id, lookbookId: r.lookbook_id, day: r.day, createdAt: r.created_at,
  pieces: (r.look_pieces ?? []).map((p: Row) => ({ pieceId: p.piece_id, x: p.x, y: p.y, scale: p.scale ?? 1, ord: p.ord }))
    .sort((a: any, b: any) => a.ord - b.ord),
})

function check<T>(res: { data: T; error: any }): T {
  if (res.error) throw new Error(res.error.message ?? String(res.error))
  return res.data
}

/** Her wardrobe in Supabase: rows in Postgres, cutouts in a private bucket. */
export class SupabaseRepo implements Repo {
  readonly demo = false
  private links = new Map<string, string>()
  constructor(private db: SupabaseClient, private userId: string) {}

  async load(): Promise<Snapshot> {
    const [pieces, looks, books, cats, settings] = await Promise.all([
      this.db.from('pieces').select('*').order('created_at', { ascending: false }),
      this.db.from('looks').select('*, look_pieces(*)'),
      this.db.from('lookbooks').select('*').order('created_at'),
      this.db.from('custom_categories').select('*').order('created_at'),
      this.db.from('settings').select('*').maybeSingle(),
    ])
    const snap: Snapshot = {
      pieces: (check(pieces) ?? []).map(toPiece),
      looks: (check(looks) ?? []).map(toLook),
      lookbooks: (check(books) ?? []).map((r: Row) => ({ id: r.id, name: r.name, createdAt: r.created_at })),
      categories: (check(cats) ?? []).map((r: Row) => ({ id: r.id, name: r.name, kind: r.kind, createdAt: r.created_at })),
      settings: { allLooksName: DEFAULT_ALL_LOOKS, joinedOn: todayKey() },
    }
    const s = check(settings) as Row | null
    if (s) {
      snap.settings = { allLooksName: s.all_looks_name || DEFAULT_ALL_LOOKS, joinedOn: s.joined_on }
    } else {
      check(await this.db.from('settings').insert({ joined_on: snap.settings.joinedOn }))
    }
    await this.sign(snap.pieces.flatMap((p) => [p.thumbPath, p.imagePath]))
    return snap
  }

  /** Signed links for many images at once (the bucket is private). */
  private async sign(paths: string[]) {
    const missing = paths.filter((p) => p && !this.links.has(p))
    for (let i = 0; i < missing.length; i += 500) {
      const chunk = missing.slice(i, i + 500)
      const { data } = await this.db.storage.from(BUCKET).createSignedUrls(chunk, LINK_SECONDS)
      data?.forEach((d) => { if (d.signedUrl && d.path) this.links.set(d.path, d.signedUrl) })
    }
  }

  imageURL(path: string) {
    return this.links.get(path)
  }

  async addPiece(p: NewPiece): Promise<Piece> {
    const id = crypto.randomUUID()
    const imagePath = `${this.userId}/${id}.png`
    const thumbPath = `${this.userId}/${id}_thumb.png`
    const store = this.db.storage.from(BUCKET)
    check(await store.upload(imagePath, p.image, { contentType: 'image/png', upsert: true }))
    check(await store.upload(thumbPath, p.thumb, { contentType: 'image/png', upsert: true }))
    const row = check(await this.db.from('pieces').insert({
      id, kind: p.kind, category_name: p.categoryName, is_wishlist: p.isWishlist, brand: p.brand,
      r: p.r, g: p.g, b: p.b, image_path: imagePath, thumb_path: thumbPath,
      ...(p.createdAt ? { created_at: p.createdAt } : {}),
    }).select().single())
    // Show the new piece straight away from memory.
    this.links.set(imagePath, URL.createObjectURL(p.image))
    this.links.set(thumbPath, URL.createObjectURL(p.thumb))
    return toPiece(row)
  }

  async updatePiece(id: string, patch: PiecePatch) {
    const row: Row = {}
    if (patch.kind !== undefined) row.kind = patch.kind
    if (patch.categoryName !== undefined) row.category_name = patch.categoryName
    if (patch.isWishlist !== undefined) row.is_wishlist = patch.isWishlist
    if (patch.brand !== undefined) row.brand = patch.brand
    check(await this.db.from('pieces').update(row).eq('id', id))
  }

  async deletePieces(ids: string[]) {
    if (!ids.length) return
    const rows = check(await this.db.from('pieces').select('image_path, thumb_path').in('id', ids)) as Row[]
    check(await this.db.from('look_pieces').delete().in('piece_id', ids))
    check(await this.db.from('pieces').delete().in('id', ids))
    await this.db.storage.from(BUCKET).remove(rows.flatMap((r) => [r.image_path, r.thumb_path]))
  }

  async saveLook(d: LookDraft): Promise<Look> {
    const id = d.id ?? crypto.randomUUID()
    const row = check(await this.db.from('looks').upsert({
      id, lookbook_id: d.lookbookId, day: d.day, ...(d.createdAt ? { created_at: d.createdAt } : {}),
    }).select().single()) as Row
    check(await this.db.from('look_pieces').delete().eq('look_id', id))
    if (d.pieces.length) {
      check(await this.db.from('look_pieces').insert(d.pieces.map((p) => ({
        look_id: id, piece_id: p.pieceId, x: p.x, y: p.y, scale: p.scale, ord: p.ord,
      }))))
    }
    return { id, lookbookId: row.lookbook_id, day: row.day, createdAt: row.created_at, pieces: d.pieces }
  }

  async setLookDay(id: string, day: string | null) {
    check(await this.db.from('looks').update({ day }).eq('id', id))
  }

  async deleteLook(id: string) {
    check(await this.db.from('looks').delete().eq('id', id))
  }

  async addLookbook(name: string): Promise<Lookbook> {
    const r = check(await this.db.from('lookbooks').insert({ name }).select().single()) as Row
    return { id: r.id, name: r.name, createdAt: r.created_at }
  }

  async renameLookbook(id: string, name: string) {
    check(await this.db.from('lookbooks').update({ name }).eq('id', id))
  }

  async addCategory(name: string, kind: Kind): Promise<CustomCategory> {
    const r = check(await this.db.from('custom_categories').insert({ name, kind }).select().single()) as Row
    return { id: r.id, name: r.name, kind: r.kind, createdAt: r.created_at }
  }

  async saveSettings(patch: Partial<Settings>) {
    const row: Row = {}
    if (patch.allLooksName !== undefined) row.all_looks_name = patch.allLooksName
    if (patch.joinedOn !== undefined) row.joined_on = patch.joinedOn
    check(await this.db.from('settings').update(row).eq('user_id', this.userId))
  }
}
