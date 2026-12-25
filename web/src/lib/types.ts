/** Where a piece sits on the canvas and what it swaps with. */
export type Kind = 'top' | 'bottom' | 'dress' | 'outerwear' | 'shoes' | 'bag' | 'accessory'

export interface Piece {
  id: string
  kind: Kind
  /** The category she sees, like "Jeans". */
  categoryName: string
  isWishlist: boolean
  brand: string
  r: number
  g: number
  b: number
  imagePath: string
  thumbPath: string
  createdAt: string
}

export interface LookPiece {
  pieceId: string
  /** 0…1 of the canvas width and height. */
  x: number
  y: number
  /** Size relative to the standard piece. */
  scale: number
  ord: number
}

export interface Look {
  id: string
  lookbookId: string | null
  /** YYYY-MM-DD, or null when it is not on the calendar. */
  day: string | null
  createdAt: string
  pieces: LookPiece[]
}

export interface Lookbook {
  id: string
  name: string
  createdAt: string
}

export interface CustomCategory {
  id: string
  name: string
  kind: Kind
  createdAt: string
}

export interface Settings {
  allLooksName: string
  /** YYYY-MM-DD: the calendar does not go back before this day. */
  joinedOn: string
}

export interface Snapshot {
  pieces: Piece[]
  looks: Look[]
  lookbooks: Lookbook[]
  categories: CustomCategory[]
  settings: Settings
}

export const DEFAULT_ALL_LOOKS = 'All my looks'
