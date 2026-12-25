/** A colour as three 0…1 channels. */
export interface RGB {
  r: number
  g: number
  b: number
}

export const NEUTRAL: RGB = { r: 0.5, g: 0.5, b: 0.5 }

/** Hue, saturation and brightness, each 0…1. */
export function hsb({ r, g, b }: RGB): { h: number; s: number; b: number } {
  const max = Math.max(r, g, b)
  const min = Math.min(r, g, b)
  const delta = max - min
  let h = 0
  if (delta > 0) {
    if (max === r) {
      h = (g - b) / delta
      if (h < 0) h += 6
    } else if (max === g) {
      h = (b - r) / delta + 2
    } else {
      h = (r - g) / delta + 4
    }
    h /= 6
  }
  return { h, s: max === 0 ? 0 : delta / max, b: max }
}

/** Perceived lightness, to order colours dark to light. */
export const luminance = ({ r, g, b }: RGB) => 0.2126 * r + 0.7152 * g + 0.0722 * b

export function distance(a: RGB, b: RGB): number {
  const dr = a.r - b.r, dg = a.g - b.g, db = a.b - b.b
  return Math.sqrt(dr * dr + dg * dg + db * db)
}

export function mean(colors: RGB[]): RGB {
  if (!colors.length) return NEUTRAL
  const n = colors.length
  return {
    r: colors.reduce((s, c) => s + c.r, 0) / n,
    g: colors.reduce((s, c) => s + c.g, 0) / n,
    b: colors.reduce((s, c) => s + c.b, 0) / n,
  }
}

export const css = ({ r, g, b }: RGB) =>
  `rgb(${Math.round(r * 255)}, ${Math.round(g * 255)}, ${Math.round(b * 255)})`

/** k-means with k = 3 over the pixels; the biggest cluster wins. */
export function dominant(pixels: RGB[], k = 3, iterations = 8): RGB {
  if (!pixels.length) return NEUTRAL
  k = Math.min(k, pixels.length)
  const sorted = [...pixels].sort((a, b) => luminance(a) - luminance(b))
  const centres: RGB[] = []
  for (let j = 0; j < k; j++) {
    const position = Math.floor(((j * 2 + 1) * sorted.length) / (2 * k))
    centres.push(sorted[Math.min(sorted.length - 1, position)])
  }
  const assignment = new Array<number>(pixels.length).fill(0)
  for (let it = 0; it < iterations; it++) {
    pixels.forEach((p, i) => {
      let best = 0
      let bestD = Infinity
      centres.forEach((c, j) => {
        const d = distance(p, c)
        if (d < bestD) { bestD = d; best = j }
      })
      assignment[i] = best
    })
    for (let j = 0; j < k; j++) {
      const members = pixels.filter((_, i) => assignment[i] === j)
      if (members.length) centres[j] = mean(members)
    }
  }
  const counts = new Array<number>(k).fill(0)
  assignment.forEach((a) => counts[a]++)
  let winner = 0
  counts.forEach((c, i) => { if (c > counts[winner]) winner = i })
  return centres[winner]
}
