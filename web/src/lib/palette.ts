import { RGB, hsb, luminance, mean } from './color'

/** One colour on the slider: the average colour of a group of her pieces. */
export interface PaletteStop {
  id: string
  color: RGB
  members: Set<string>
}

/** Neutrals are grouped by lightness; colours by hue family and lightness. */
export function bucket(color: RGB): string {
  const { h, s, b } = hsb(color)
  if (s < 0.18 || b < 0.14) {
    if (b < 0.22) return 'n0-black'
    if (b < 0.45) return 'n1-charcoal'
    if (b < 0.7) return 'n2-grey'
    if (b < 0.88) return 'n3-stone'
    return 'n4-white'
  }
  const family = Math.round(h * 12) % 12
  return `h${family}-${b < 0.5 ? 'dark' : 'light'}`
}

/** The slider's colours from the pieces in view, dark to light. */
export function buildPalette(colors: Array<[string, RGB]>): PaletteStop[] {
  const groups = new Map<string, Array<[string, RGB]>>()
  for (const entry of colors) {
    const key = bucket(entry[1])
    groups.set(key, [...(groups.get(key) ?? []), entry])
  }
  return [...groups.entries()]
    .map(([id, entries]) => ({
      id,
      color: mean(entries.map((e) => e[1])),
      members: new Set(entries.map((e) => e[0])),
    }))
    .sort((a, b) => luminance(a.color) - luminance(b.color))
}

function sortKey(c: RGB): [number, number, number] {
  if (bucket(c).startsWith('n')) return [0, 0, luminance(c)]
  return [1, Math.round(hsb(c).h * 12) % 12, luminance(c)]
}

/** Closet colour order: neutrals dark to light, then around the hue wheel. */
export function colourCompare(a: RGB, b: RGB): number {
  const ka = sortKey(a), kb = sortKey(b)
  return ka[0] - kb[0] || ka[1] - kb[1] || ka[2] - kb[2]
}

/** The stop nearest to a slider position between 0 and 1. */
export function stopAt(position: number, stops: PaletteStop[]): PaletteStop | undefined {
  if (!stops.length) return undefined
  const p = Math.min(1, Math.max(0, position))
  return stops[Math.round(p * (stops.length - 1))]
}
