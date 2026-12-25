import type { Kind } from './types'

/** The canvas has one fixed shape (width ÷ height), so previews match it. */
export const ASPECT = 0.6
/** Size of a piece at scale 1, as a share of the canvas width. */
export const PIECE_SHARE = 0.38
export const MIN_SCALE = 0.4
export const MAX_SCALE = 2.6

/** Where a new piece of this kind lands on an empty canvas. */
export function slot(kind: Kind): { x: number; y: number } {
  switch (kind) {
    case 'outerwear': return { x: 0.28, y: 0.2 }
    case 'top': return { x: 0.72, y: 0.22 }
    case 'dress': return { x: 0.5, y: 0.4 }
    case 'bottom': return { x: 0.5, y: 0.52 }
    case 'shoes': return { x: 0.26, y: 0.82 }
    case 'bag': return { x: 0.74, y: 0.78 }
    case 'accessory': return { x: 0.76, y: 0.5 }
  }
}

/** The largest canvas-shaped box inside a space. */
export function fit(width: number, height: number): { width: number; height: number } {
  if (width <= 0 || height <= 0) return { width: 0, height: 0 }
  const w = Math.min(width, height * ASPECT)
  return { width: w, height: w / ASPECT }
}

/**
 * Maps canvas positions (0…1) into a space so the pieces' bounding box, not
 * the whole canvas, fills it. Relative places and sizes stay as styled.
 */
export function outfitFrame(
  pieces: Array<{ x: number; y: number; scale: number }>,
  space: { width: number; height: number },
  margin: number,
) {
  const height = 1 / ASPECT
  const s = PIECE_SHARE
  const lefts = pieces.map((p) => p.x - (s * p.scale) / 2)
  const rights = pieces.map((p) => p.x + (s * p.scale) / 2)
  const tops = pieces.map((p) => p.y * height - (s * p.scale) / 2)
  const bottoms = pieces.map((p) => p.y * height + (s * p.scale) / 2)
  const minX = pieces.length ? Math.min(...lefts) : 0.5 - s / 2
  const maxX = pieces.length ? Math.max(...rights) : 0.5 + s / 2
  const minY = pieces.length ? Math.min(...tops) : height / 2 - s / 2
  const maxY = pieces.length ? Math.max(...bottoms) : height / 2 + s / 2
  const usableW = Math.max(1, space.width * (1 - 2 * margin))
  const usableH = Math.max(1, space.height * (1 - 2 * margin))
  const k = Math.min(usableW / Math.max(maxX - minX, 0.01), usableH / Math.max(maxY - minY, 0.01))
  const cx = (minX + maxX) / 2
  const cy = (minY + maxY) / 2
  return {
    /** Drawn size of a piece at scale 1. */
    side: s * k,
    point: (x: number, y: number) => ({
      x: space.width / 2 + (x - cx) * k,
      y: space.height / 2 + (y * height - cy) * k,
    }),
  }
}
