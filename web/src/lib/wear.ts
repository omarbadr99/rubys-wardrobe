import type { Look } from './types'
import { todayKey } from './dates'

export interface WearStats {
  times: number
  last: string | null
  /** Other pieces she wore it with, most recent first. */
  wornWith: string[]
}

/** Worn = in a look on a day that is already over. */
export const isWorn = (look: Look, today = todayKey()) => !!look.day && look.day < today

export function wearStats(pieceId: string, looks: Look[], today = todayKey()): WearStats {
  const worn = looks
    .filter((l) => isWorn(l, today) && l.pieces.some((p) => p.pieceId === pieceId))
    .sort((a, b) => (b.day ?? '').localeCompare(a.day ?? ''))
  const seen = new Set([pieceId])
  const wornWith: string[] = []
  for (const look of worn) {
    for (const p of [...look.pieces].sort((a, b) => a.ord - b.ord)) {
      if (!seen.has(p.pieceId)) { seen.add(p.pieceId); wornWith.push(p.pieceId) }
    }
  }
  return { times: worn.length, last: worn[0]?.day ?? null, wornWith }
}

/** The newest look on each day. */
export function looksByDay(looks: Look[]): Map<string, Look> {
  const map = new Map<string, Look>()
  for (const look of looks) {
    if (!look.day) continue
    const existing = map.get(look.day)
    if (existing && existing.createdAt > look.createdAt) continue
    map.set(look.day, look)
  }
  return map
}

/** Planned looks by day, then the rest by when they were made. */
export const bookOrder = (looks: Look[]) =>
  [...looks].sort((a, b) => (a.day ?? a.createdAt.slice(0, 10)).localeCompare(b.day ?? b.createdAt.slice(0, 10)))
