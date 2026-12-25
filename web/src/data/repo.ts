import type { CustomCategory, Kind, Look, LookPiece, Lookbook, Piece, Settings, Snapshot } from '../lib/types'

export interface NewPiece {
  kind: Kind
  categoryName: string
  isWishlist: boolean
  brand: string
  r: number
  g: number
  b: number
  image: Blob
  thumb: Blob
  /** Keep an old creation date (bringing pieces over from a backup). */
  createdAt?: string
}

export interface LookDraft {
  id?: string
  lookbookId: string | null
  day: string | null
  pieces: LookPiece[]
  createdAt?: string
}

export type PiecePatch = Partial<Pick<Piece, 'kind' | 'categoryName' | 'isWishlist' | 'brand'>>

/** Everything the screens need from storage. Supabase in the app, memory in demo mode. */
export interface Repo {
  readonly demo: boolean
  load(): Promise<Snapshot>
  /** A displayable URL for a stored image. */
  imageURL(path: string): string | undefined
  addPiece(p: NewPiece): Promise<Piece>
  updatePiece(id: string, patch: PiecePatch): Promise<void>
  deletePieces(ids: string[]): Promise<void>
  saveLook(draft: LookDraft): Promise<Look>
  setLookDay(id: string, day: string | null): Promise<void>
  deleteLook(id: string): Promise<void>
  addLookbook(name: string): Promise<Lookbook>
  renameLookbook(id: string, name: string): Promise<void>
  addCategory(name: string, kind: Kind): Promise<CustomCategory>
  saveSettings(patch: Partial<Settings>): Promise<void>
}
