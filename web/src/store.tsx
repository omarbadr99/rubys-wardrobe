import { createContext, ReactNode, useCallback, useContext, useEffect, useMemo, useRef, useState } from 'react'
import type { CustomCategory, Kind, Look, Lookbook, Piece, Snapshot } from './lib/types'
import { DEFAULT_ALL_LOOKS } from './lib/types'
import { todayKey } from './lib/dates'
import type { LookDraft, NewPiece, PiecePatch, Repo } from './data/repo'

/** What opens the canvas: a new look, one started from a piece, or a saved look to edit. */
export interface CanvasRequest {
  startPieceId?: string
  editLookId?: string
  day?: string
}

export type Route =
  | { name: 'item'; pieceId: string }
  | { name: 'settings' }
  | { name: 'lookbook'; lookbookId: string | null }

interface Store {
  snap: Snapshot
  repo: Repo
  url: (path: string) => string | undefined
  piece: (id: string) => Piece | undefined
  toast: string | null
  say: (text: string) => void
  busy: boolean
  // Navigation
  tab: 'closet' | 'looks'
  setTab: (t: 'closet' | 'looks') => void
  stack: Route[]
  push: (r: Route) => void
  pop: () => void
  popAll: () => void
  canvas: CanvasRequest | null
  openCanvas: (r: CanvasRequest | null) => void
  importing: boolean
  setImporting: (v: boolean) => void
  // Changes
  addPiece: (p: NewPiece) => Promise<Piece>
  updatePiece: (id: string, patch: PiecePatch) => Promise<void>
  deletePieces: (ids: string[]) => Promise<void>
  saveLook: (d: LookDraft) => Promise<{ look: Look; replaced: boolean }>
  setLookDay: (id: string, day: string | null) => Promise<void>
  addLookbook: (name: string) => Promise<Lookbook>
  renameLookbook: (id: string | null, name: string) => Promise<void>
  addCategory: (name: string, kind: Kind) => Promise<CustomCategory>
}

const Ctx = createContext<Store | null>(null)

export const useStore = () => {
  const s = useContext(Ctx)
  if (!s) throw new Error('useStore outside StoreProvider')
  return s
}

const empty: Snapshot = {
  pieces: [], looks: [], lookbooks: [], categories: [],
  settings: { allLooksName: DEFAULT_ALL_LOOKS, joinedOn: todayKey() },
}

/** The joining day never sits after her first piece or a planned look. */
function earliestDay(snap: Snapshot): string {
  const days = [
    snap.settings.joinedOn,
    ...snap.pieces.map((p) => p.createdAt.slice(0, 10)),
    ...snap.looks.flatMap((l) => (l.day ? [l.day] : [])),
    todayKey(),
  ]
  return days.sort()[0]
}

export function StoreProvider({ repo, children }: { repo: Repo; children: ReactNode }) {
  const [snap, setSnap] = useState<Snapshot>(empty)
  const [busy, setBusy] = useState(true)
  const [toast, setToast] = useState<string | null>(null)
  const [tab, setTab] = useState<'closet' | 'looks'>('closet')
  const [stack, setStack] = useState<Route[]>([])
  const [canvas, openCanvas] = useState<CanvasRequest | null>(null)
  const [importing, setImporting] = useState(false)
  const toastTimer = useRef<number>()

  const say = useCallback((text: string) => {
    setToast(text)
    window.clearTimeout(toastTimer.current)
    toastTimer.current = window.setTimeout(() => setToast(null), 2200)
  }, [])

  const fail = useCallback((e: unknown) => {
    say(e instanceof Error ? e.message : 'Something went wrong')
    throw e
  }, [say])

  useEffect(() => {
    let live = true
    repo.load().then((s) => {
      if (!live) return
      const joined = earliestDay(s)
      if (joined !== s.settings.joinedOn) {
        s.settings.joinedOn = joined
        repo.saveSettings({ joinedOn: joined }).catch(() => {})
      }
      setSnap(s)
      setBusy(false)
    }).catch((e) => { setBusy(false); say(e instanceof Error ? e.message : 'Could not load your wardrobe') })
    return () => { live = false }
  }, [repo, say])

  const store = useMemo<Store>(() => ({
    snap, repo, busy, toast, say,
    url: (path) => repo.imageURL(path),
    piece: (id) => snap.pieces.find((p) => p.id === id),
    tab, setTab,
    stack,
    push: (r) => setStack((s) => [...s, r]),
    pop: () => setStack((s) => s.slice(0, -1)),
    popAll: () => setStack([]),
    canvas, openCanvas,
    importing, setImporting,

    addPiece: async (p) => {
      const piece = await repo.addPiece(p).catch(fail)
      setSnap((s) => ({
        ...s,
        pieces: [piece, ...s.pieces],
        settings: { ...s.settings, joinedOn: [s.settings.joinedOn, piece.createdAt.slice(0, 10)].sort()[0] },
      }))
      return piece
    },
    updatePiece: async (id, patch) => {
      setSnap((s) => ({ ...s, pieces: s.pieces.map((p) => (p.id === id ? { ...p, ...patch } : p)) }))
      await repo.updatePiece(id, patch).catch(fail)
    },
    deletePieces: async (ids) => {
      setSnap((s) => ({
        ...s,
        pieces: s.pieces.filter((p) => !ids.includes(p.id)),
        looks: s.looks.map((l) => ({ ...l, pieces: l.pieces.filter((p) => !ids.includes(p.pieceId)) })),
      }))
      await repo.deletePieces(ids).catch(fail)
    },
    saveLook: async (d) => {
      // One look per day: an earlier look on that day leaves the calendar
      // but stays in All my looks.
      const others = d.day ? snap.looks.filter((l) => l.day === d.day && l.id !== d.id) : []
      for (const o of others) await repo.setLookDay(o.id, null).catch(fail)
      const look = await repo.saveLook(d).catch(fail)
      setSnap((s) => ({
        ...s,
        looks: [
          ...s.looks.filter((l) => l.id !== look.id).map((l) => (others.some((o) => o.id === l.id) ? { ...l, day: null } : l)),
          look,
        ],
      }))
      return { look, replaced: others.length > 0 }
    },
    setLookDay: async (id, day) => {
      setSnap((s) => ({ ...s, looks: s.looks.map((l) => (l.id === id ? { ...l, day } : l)) }))
      await repo.setLookDay(id, day).catch(fail)
    },
    addLookbook: async (name) => {
      const book = await repo.addLookbook(name).catch(fail)
      setSnap((s) => ({ ...s, lookbooks: [...s.lookbooks, book] }))
      return book
    },
    renameLookbook: async (id, name) => {
      if (id) {
        setSnap((s) => ({ ...s, lookbooks: s.lookbooks.map((b) => (b.id === id ? { ...b, name } : b)) }))
        await repo.renameLookbook(id, name).catch(fail)
      } else {
        setSnap((s) => ({ ...s, settings: { ...s.settings, allLooksName: name } }))
        await repo.saveSettings({ allLooksName: name }).catch(fail)
      }
    },
    addCategory: async (name, kind) => {
      const c = await repo.addCategory(name, kind).catch(fail)
      setSnap((s) => ({ ...s, categories: [...s.categories, c] }))
      return c
    },
  }), [snap, repo, busy, toast, say, fail, tab, stack, canvas, importing])

  return <Ctx.Provider value={store}>{children}</Ctx.Provider>
}
