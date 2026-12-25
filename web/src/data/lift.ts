import { dominant, type RGB } from '../lib/color'
import { guessFromAspect, type CategoryDef } from '../lib/categories'

/** A photo with its background lifted, ready to sort and save. */
export interface Lifted {
  id: string
  image: Blob
  thumb: Blob
  url: string
  thumbUrl: string
  color: RGB
  category: CategoryDef
}

const MAX_INPUT = 1400
const MAX_IMAGE = 1024
const THUMB = 360

function canvas(w: number, h: number) {
  const c = document.createElement('canvas')
  c.width = Math.max(1, Math.round(w))
  c.height = Math.max(1, Math.round(h))
  return c
}

const toBlob = (c: HTMLCanvasElement) =>
  new Promise<Blob>((resolve, reject) => c.toBlob((b) => (b ? resolve(b) : reject(new Error('Could not save image'))), 'image/png'))

async function bitmap(source: Blob): Promise<ImageBitmap> {
  return createImageBitmap(source, { imageOrientation: 'from-image' } as ImageBitmapOptions)
}

/** The photo scaled down so the cutout model runs quickly on a phone. */
async function scaled(file: Blob): Promise<Blob> {
  const bmp = await bitmap(file)
  const k = Math.min(1, MAX_INPUT / Math.max(bmp.width, bmp.height))
  const c = canvas(bmp.width * k, bmp.height * k)
  c.getContext('2d')!.drawImage(bmp, 0, 0, c.width, c.height)
  bmp.close()
  return toBlob(c)
}

let modelReady: Promise<typeof import('@imgly/background-removal')> | null = null
const model = () => (modelReady ??= import('@imgly/background-removal'))

/** Starts downloading the cutout model before the first photo needs it. */
export function warmUp() {
  model().then((m) => m.preload({ model: 'isnet_quint8' })).catch(() => {})
}

/** Lifts the piece off its background. Falls back to the photo itself. */
async function removeBackground(input: Blob, demo: boolean): Promise<Blob> {
  if (demo) return input
  try {
    const m = await model()
    return await m.removeBackground(input, { model: 'isnet_quint8', output: { format: 'image/png' } })
  } catch {
    return input
  }
}

/**
 * Crops to the visible piece, pads it to a square, and works out its main
 * colour and a first guess at its category from its shape.
 */
async function finish(cutout: Blob): Promise<Omit<Lifted, 'id' | 'url' | 'thumbUrl'>> {
  const bmp = await bitmap(cutout)
  const src = canvas(bmp.width, bmp.height)
  const ctx = src.getContext('2d', { willReadFrequently: true })!
  ctx.drawImage(bmp, 0, 0)
  bmp.close()
  const { data, width, height } = ctx.getImageData(0, 0, src.width, src.height)
  let minX = width, minY = height, maxX = -1, maxY = -1
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      if (data[(y * width + x) * 4 + 3] > 16) {
        if (x < minX) minX = x
        if (x > maxX) maxX = x
        if (y < minY) minY = y
        if (y > maxY) maxY = y
      }
    }
  }
  if (maxX < 0) { minX = 0; minY = 0; maxX = width - 1; maxY = height - 1 }
  const cw = maxX - minX + 1
  const ch = maxY - minY + 1

  // Square with a little room, like the native app's cutouts.
  const side = Math.max(cw, ch) * 1.08
  const out = Math.min(MAX_IMAGE, side)
  const k = out / side
  const square = canvas(out, out)
  square.getContext('2d')!.drawImage(
    src, minX, minY, cw, ch,
    (out - cw * k) / 2, (out - ch * k) / 2, cw * k, ch * k,
  )
  const thumbCanvas = canvas(THUMB, THUMB)
  thumbCanvas.getContext('2d')!.drawImage(square, 0, 0, THUMB, THUMB)

  // Main colour from the visible pixels, sampled small.
  const sample = canvas(40, 40)
  const sctx = sample.getContext('2d', { willReadFrequently: true })!
  sctx.drawImage(square, 0, 0, 40, 40)
  const px = sctx.getImageData(0, 0, 40, 40).data
  const pixels: RGB[] = []
  for (let i = 0; i < px.length; i += 4) {
    if (px[i + 3] / 255 > 0.6) pixels.push({ r: px[i] / 255, g: px[i + 1] / 255, b: px[i + 2] / 255 })
  }

  return {
    image: await toBlob(square),
    thumb: await toBlob(thumbCanvas),
    color: dominant(pixels),
    category: guessFromAspect(ch / cw),
  }
}

export async function lift(file: Blob, demo: boolean): Promise<Lifted> {
  const input = await scaled(file)
  const cutout = await removeBackground(input, demo)
  const done = await finish(cutout)
  return {
    id: crypto.randomUUID(),
    ...done,
    url: URL.createObjectURL(done.image),
    thumbUrl: URL.createObjectURL(done.thumb),
  }
}

/** A thumbnail from a stored cutout (bringing pieces over from a backup). */
export async function thumbnailOf(image: Blob): Promise<Blob> {
  const bmp = await bitmap(image)
  const c = canvas(THUMB, THUMB)
  const k = Math.min(THUMB / bmp.width, THUMB / bmp.height)
  c.getContext('2d')!.drawImage(bmp, (THUMB - bmp.width * k) / 2, (THUMB - bmp.height * k) / 2, bmp.width * k, bmp.height * k)
  bmp.close()
  return toBlob(c)
}
