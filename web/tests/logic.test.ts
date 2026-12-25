import { describe, expect, it } from 'vitest'
import { bucket, buildPalette, colourCompare, stopAt } from '../src/lib/palette'
import { dominant, hsb } from '../src/lib/color'
import { categoriesInUse, guessFromAspect, defaultName, allCategories, matches } from '../src/lib/categories'
import { wearStats, looksByDay, bookOrder } from '../src/lib/wear'
import { outfitFrame } from '../src/lib/canvas'
import { monthCells, dayKey, monday } from '../src/lib/dates'
import { summary } from '../src/screens/ImportFlow'
import type { Look, Piece } from '../src/lib/types'

const piece = (id: string, over: Partial<Piece> = {}): Piece => ({
  id, kind: 'top', categoryName: '', isWishlist: false, brand: '', r: 0.5, g: 0.5, b: 0.5,
  imagePath: '', thumbPath: '', createdAt: '2026-11-01T00:00:00Z', ...over,
})
const look = (id: string, day: string | null, ids: string[], createdAt = '2026-11-01T00:00:00Z'): Look => ({
  id, lookbookId: null, day, createdAt, pieces: ids.map((p, ord) => ({ pieceId: p, x: 0.5, y: 0.5, scale: 1, ord })),
})

describe('colour', () => {
  it('groups neutrals by lightness and colours by hue', () => {
    expect(bucket({ r: 0.05, g: 0.05, b: 0.05 })).toBe('n0-black')
    expect(bucket({ r: 0.95, g: 0.95, b: 0.94 })).toBe('n4-white')
    expect(bucket({ r: 0.2, g: 0.3, b: 0.6 })).toMatch(/^h\d+-/)
  })

  it('orders the palette dark to light and picks stops by position', () => {
    const stops = buildPalette([['a', { r: 0.9, g: 0.9, b: 0.9 }], ['b', { r: 0.05, g: 0.05, b: 0.05 }]])
    expect(stops.map((s) => s.id)).toEqual(['n0-black', 'n4-white'])
    expect(stopAt(0, stops)?.id).toBe('n0-black')
    expect(stopAt(1, stops)?.id).toBe('n4-white')
    expect(stopAt(0.5, [])).toBeUndefined()
  })

  it('sorts neutrals before colours', () => {
    const grey = { r: 0.5, g: 0.5, b: 0.5 }, red = { r: 0.8, g: 0.1, b: 0.1 }
    expect(colourCompare(grey, red)).toBeLessThan(0)
  })

  it('finds the main colour of a piece', () => {
    const navy = { r: 0.1, g: 0.15, b: 0.35 }
    const pixels = [...Array(80).fill(navy), ...Array(10).fill({ r: 1, g: 1, b: 1 })]
    const d = dominant(pixels)
    expect(Math.abs(d.b - navy.b)).toBeLessThan(0.05)
    expect(hsb({ r: 1, g: 0, b: 0 }).h).toBe(0)
  })
})

describe('categories', () => {
  it('guesses from the cutout shape', () => {
    expect(guessFromAspect(2).name).toBe('Trousers')
    expect(guessFromAspect(0.5).name).toBe('Shoes')
    expect(guessFromAspect(1).name).toBe('Tops')
  })

  it('shows only categories in use, in the usual order, with hers after', () => {
    const custom = [{ id: 'c', name: 'Linen', kind: 'top' as const, createdAt: '2026-01-01' }]
    const pieces = [piece('1', { categoryName: 'Jeans', kind: 'bottom' }), piece('2'), piece('3', { categoryName: 'Linen' })]
    expect(categoriesInUse(pieces, custom)).toEqual(['Tops', 'Jeans', 'Linen'])
    expect(defaultName('outerwear')).toBe('Jackets & coats')
    expect(allCategories(custom).at(-1)?.name).toBe('Linen')
  })

  it('searches brand and category', () => {
    const p = piece('1', { brand: 'Polène', categoryName: 'Bags', kind: 'bag' })
    expect(matches(p, 'pol')).toBe(true)
    expect(matches(p, 'bag')).toBe(true)
    expect(matches(p, 'zara')).toBe(false)
  })

  it('summarises an import', () => {
    expect(summary(7, 0)).toBe('7 added to your closet')
    expect(summary(0, 2)).toBe('2 added to your wishlist')
    expect(summary(5, 2)).toBe('5 to your closet, 2 to your wishlist')
  })
})

describe('wear', () => {
  it('counts looks on past days only, and lists what it was worn with', () => {
    const looks = [look('a', '2026-11-10', ['jeans', 'knit']), look('b', '2026-11-20', ['jeans', 'coat']), look('c', '2026-12-30', ['jeans'])]
    const s = wearStats('jeans', looks, '2026-12-01')
    expect(s.times).toBe(2)
    expect(s.last).toBe('2026-11-20')
    expect(s.wornWith).toEqual(['coat', 'knit'])
  })

  it('keeps the newest look per day and orders lookbooks by day', () => {
    const looks = [look('old', '2026-11-10', [], '2026-11-01'), look('new', '2026-11-10', [], '2026-11-05'), look('free', null, [], '2026-10-01')]
    expect(looksByDay(looks).get('2026-11-10')?.id).toBe('new')
    expect(bookOrder(looks)[0].id).toBe('free')
  })
})

describe('canvas', () => {
  it('zooms a look so its pieces fill the space', () => {
    const one = outfitFrame([{ x: 0.5, y: 0.5, scale: 1 }], { width: 100, height: 100 }, 0)
    expect(one.side).toBeCloseTo(100)
    expect(one.point(0.5, 0.5)).toEqual({ x: 50, y: 50 })
    const big = outfitFrame([{ x: 0.5, y: 0.5, scale: 2 }], { width: 100, height: 100 }, 0)
    expect(big.side * 2).toBeCloseTo(100)
  })
})

describe('dates', () => {
  it('lays out months from Monday', () => {
    const cells = monthCells(new Date(2026, 11, 1)) // December 2026 starts on a Tuesday
    expect(cells[0]).toBeNull()
    expect(cells[1]?.getDate()).toBe(1)
    expect(cells.length % 7).toBe(0)
    expect(dayKey(monday(new Date(2026, 11, 25)))).toBe('2026-12-21')
  })
})
