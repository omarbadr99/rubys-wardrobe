import type { CustomCategory, Kind, Look, Lookbook, Piece, Settings, Snapshot } from '../lib/types'
import { DEFAULT_ALL_LOOKS } from '../lib/types'
import { todayKey } from '../lib/dates'
import type { LookDraft, NewPiece, PiecePatch, Repo } from './repo'

/** Keeps everything in memory: for trying the app and for tests, no account needed. */
export class DemoRepo implements Repo {
  readonly demo = true
  private snap: Snapshot = {
    pieces: [], looks: [], lookbooks: [], categories: [],
    settings: { allLooksName: DEFAULT_ALL_LOOKS, joinedOn: todayKey() },
  }
  private links = new Map<string, string>()

  async load() { return structuredClone(this.snap) }
  imageURL(path: string) { return this.links.get(path) }

  async addPiece(p: NewPiece): Promise<Piece> {
    const id = crypto.randomUUID()
    const piece: Piece = {
      id, kind: p.kind, categoryName: p.categoryName, isWishlist: p.isWishlist, brand: p.brand,
      r: p.r, g: p.g, b: p.b, imagePath: `${id}.png`, thumbPath: `${id}_thumb.png`,
      createdAt: p.createdAt ?? new Date().toISOString(),
    }
    this.links.set(piece.imagePath, URL.createObjectURL(p.image))
    this.links.set(piece.thumbPath, URL.createObjectURL(p.thumb))
    this.snap.pieces.unshift(piece)
    return piece
  }

  async updatePiece(id: string, patch: PiecePatch) {
    const p = this.snap.pieces.find((x) => x.id === id)
    if (p) Object.assign(p, patch)
  }

  async deletePieces(ids: string[]) {
    this.snap.pieces = this.snap.pieces.filter((p) => !ids.includes(p.id))
    this.snap.looks.forEach((l) => { l.pieces = l.pieces.filter((p) => !ids.includes(p.pieceId)) })
  }

  async saveLook(d: LookDraft): Promise<Look> {
    const look: Look = {
      id: d.id ?? crypto.randomUUID(), lookbookId: d.lookbookId, day: d.day,
      createdAt: this.snap.looks.find((l) => l.id === d.id)?.createdAt ?? d.createdAt ?? new Date().toISOString(),
      pieces: d.pieces,
    }
    this.snap.looks = [...this.snap.looks.filter((l) => l.id !== look.id), look]
    return look
  }

  async setLookDay(id: string, day: string | null) {
    const l = this.snap.looks.find((x) => x.id === id)
    if (l) l.day = day
  }

  async deleteLook(id: string) { this.snap.looks = this.snap.looks.filter((l) => l.id !== id) }

  async addLookbook(name: string): Promise<Lookbook> {
    const b = { id: crypto.randomUUID(), name, createdAt: new Date().toISOString() }
    this.snap.lookbooks.push(b)
    return b
  }

  async renameLookbook(id: string, name: string) {
    const b = this.snap.lookbooks.find((x) => x.id === id)
    if (b) b.name = name
  }

  async addCategory(name: string, kind: Kind): Promise<CustomCategory> {
    const c = { id: crypto.randomUUID(), name, kind, createdAt: new Date().toISOString() }
    this.snap.categories.push(c)
    return c
  }

  async saveSettings(patch: Partial<Settings>) { Object.assign(this.snap.settings, patch) }
}
