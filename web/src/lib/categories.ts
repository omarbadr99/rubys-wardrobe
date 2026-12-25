import type { CustomCategory, Kind, Piece } from './types'

export interface CategoryDef {
  name: string
  kind: Kind
}

/** Built-in categories, in the order the closet tabs show them. */
export const BUILT_IN: CategoryDef[] = [
  { name: 'T-shirts & tanks', kind: 'top' },
  { name: 'Shirts & blouses', kind: 'top' },
  { name: 'Tops', kind: 'top' },
  { name: 'Knitwear', kind: 'top' },
  { name: 'Sweatshirts & hoodies', kind: 'top' },
  { name: 'Trousers', kind: 'bottom' },
  { name: 'Jeans', kind: 'bottom' },
  { name: 'Shorts', kind: 'bottom' },
  { name: 'Skirts', kind: 'bottom' },
  { name: 'Dresses', kind: 'dress' },
  { name: 'Jumpsuits', kind: 'dress' },
  { name: 'Jackets & coats', kind: 'outerwear' },
  { name: 'Blazers', kind: 'outerwear' },
  { name: 'Shoes', kind: 'shoes' },
  { name: 'Bags', kind: 'bag' },
  { name: 'Accessories', kind: 'accessory' },
  { name: 'Swimwear', kind: 'dress' },
  { name: 'Sportswear', kind: 'top' },
]

export const KINDS: Array<{ kind: Kind; label: string }> = [
  { kind: 'top', label: 'Top' },
  { kind: 'bottom', label: 'Bottom' },
  { kind: 'dress', label: 'Dress' },
  { kind: 'outerwear', label: 'Outer' },
  { kind: 'shoes', label: 'Shoes' },
  { kind: 'bag', label: 'Bag' },
  { kind: 'accessory', label: 'Other' },
]

export function defaultName(kind: Kind): string {
  switch (kind) {
    case 'top': return 'Tops'
    case 'bottom': return 'Trousers'
    case 'dress': return 'Dresses'
    case 'outerwear': return 'Jackets & coats'
    case 'shoes': return 'Shoes'
    case 'bag': return 'Bags'
    case 'accessory': return 'Accessories'
  }
}

export const named = (name: string) => BUILT_IN.find((c) => c.name === name)

/** Built-ins first, then hers, oldest first. */
export function allCategories(custom: CustomCategory[]): CategoryDef[] {
  const builtIn = new Set(BUILT_IN.map((c) => c.name))
  const mine = [...custom]
    .sort((a, b) => a.createdAt.localeCompare(b.createdAt))
    .map((c) => ({ name: c.name, kind: c.kind }))
    .filter((c) => !builtIn.has(c.name))
  return [...BUILT_IN, ...mine]
}

export const categoryOf = (p: Piece) => p.categoryName || defaultName(p.kind)

/** Only categories that have pieces, in the usual order. */
export function categoriesInUse(pieces: Piece[], custom: CustomCategory[]): string[] {
  const used = new Set(pieces.map(categoryOf))
  const ordered = allCategories(custom).map((c) => c.name).filter((n) => used.has(n))
  const others = [...used].filter((n) => !ordered.includes(n)).sort()
  return [...ordered, ...others]
}

/** Without an image classifier, the cutout's shape decides. */
export function guessFromAspect(heightOverWidth: number): CategoryDef {
  if (heightOverWidth >= 1.45) return named('Trousers')!
  if (heightOverWidth <= 0.7) return named('Shoes')!
  return named('Tops')!
}

export function matches(p: Piece, query: string): boolean {
  const q = query.trim().toLowerCase()
  if (!q) return true
  return p.brand.toLowerCase().includes(q) || categoryOf(p).toLowerCase().includes(q)
}
