import type { Look, Piece } from '../lib/types'
import { outfitFrame } from '../lib/canvas'

/** Draws a look on white and opens the share sheet (or downloads it). */
export async function shareLook(look: Look, piece: (id: string) => Piece | undefined, url: (path: string) => string | undefined) {
  const W = 1080, H = 1350
  const canvas = document.createElement('canvas')
  canvas.width = W; canvas.height = H
  const ctx = canvas.getContext('2d')!
  ctx.fillStyle = '#fff'
  ctx.fillRect(0, 0, W, H)
  const pieces = look.pieces.filter((p) => piece(p.pieceId))
  const frame = outfitFrame(pieces, { width: W, height: H }, 0.08)
  for (const p of pieces) {
    const src = url(piece(p.pieceId)!.imagePath)
    if (!src) continue
    const img = await new Promise<HTMLImageElement | null>((resolve) => {
      const i = new Image()
      i.crossOrigin = 'anonymous'
      i.onload = () => resolve(i)
      i.onerror = () => resolve(null)
      i.src = src
    })
    if (!img) continue
    const pt = frame.point(p.x, p.y)
    const side = frame.side * p.scale
    ctx.drawImage(img, pt.x - side / 2, pt.y - side / 2, side, side)
  }
  const blob = await new Promise<Blob | null>((r) => canvas.toBlob(r, 'image/png'))
  if (!blob) return
  const file = new File([blob], 'look.png', { type: 'image/png' })
  if (navigator.canShare?.({ files: [file] })) {
    await navigator.share({ files: [file] }).catch(() => {})
  } else {
    const a = document.createElement('a')
    a.href = URL.createObjectURL(blob)
    a.download = 'look.png'
    a.click()
  }
}
