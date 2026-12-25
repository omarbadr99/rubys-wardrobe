import { useEffect, useRef, useState } from 'react'
import { useStore } from '../store'
import {
  addDays, addMonths, dayKey, monday, monthCells, monthStart, monthYear, parseDay, todayKey, WEEKDAY_LETTERS,
} from '../lib/dates'
import { looksByDay } from '../lib/wear'
import { Button, Caps, Footer, IconButton, Sheet } from './kit'
import { LookPreview } from './pieces'

export function WeekdayLetters({ pad = 12 }: { pad?: number }) {
  return (
    <div style={{ display: 'grid', gridTemplateColumns: 'repeat(7, 1fr)', height: 24, alignItems: 'center', padding: `0 ${pad}px` }}>
      {WEEKDAY_LETTERS.map((l, i) => <Caps key={i} size={9} className="muted" style={{ textAlign: 'center' }}>{l}</Caps>)}
    </div>
  )
}

/**
 * Seven days at a time. Swipe sideways (or use the arrows) to move a week; it
 * runs on for years and back to the week she joined. Days that already have
 * a look show it, small. Tap a day to pick it; tap again to clear.
 */
export function WeekStrip({ value, onChange, skipLookId }: { value: string | null; onChange: (d: string | null) => void; skipLookId?: string }) {
  const s = useStore()
  const first = monday(parseDay(s.snap.settings.joinedOn))
  const weeks = Math.round((monday(new Date()).getTime() - first.getTime()) / (7 * 86400000)) + 520
  const startWeek = Math.max(0, Math.round((monday(value ? parseDay(value) : new Date()).getTime() - first.getTime()) / (7 * 86400000)))
  const [week, setWeek] = useState(startWeek)
  const pager = useRef<HTMLDivElement>(null)
  const byDay = looksByDay(s.snap.looks.filter((l) => l.id !== skipLookId))
  const today = todayKey()

  useEffect(() => { const el = pager.current; if (el) el.scrollLeft = startWeek * el.clientWidth }, []) // eslint-disable-line react-hooks/exhaustive-deps
  const go = (w: number) => {
    const el = pager.current
    const next = Math.min(weeks - 1, Math.max(0, w))
    el?.scrollTo({ left: next * el.clientWidth, behavior: 'smooth' })
  }
  // Only the weeks near the one in view are drawn.
  const near = (w: number) => Math.abs(w - week) <= 2

  return (
    <div style={{ display: 'flex', alignItems: 'center' }}>
      <IconButton icon="back" label="Previous week" disabled={week <= 0} onClick={() => go(week - 1)} />
      <div className="pager" ref={pager} style={{ flex: 1, height: 112 }}
        onScroll={(e) => setWeek(Math.round(e.currentTarget.scrollLeft / e.currentTarget.clientWidth))}>
        {Array.from({ length: weeks }, (_, w) => (
          <div key={w} style={{ display: 'grid', gridTemplateColumns: 'repeat(7, 1fr)' }}>
            {near(w) && Array.from({ length: 7 }, (_, d) => {
              const date = addDays(first, w * 7 + d)
              const key = dayKey(date)
              const on = key === value
              const allowed = key >= s.snap.settings.joinedOn
              const look = byDay.get(key)
              return (
                <button key={d} disabled={!allowed} onClick={() => onChange(on ? null : key)}
                  style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 4, padding: '6px 0', height: 112,
                    outline: on ? '1px solid var(--ink)' : key === today ? '1px solid var(--line)' : 'none', outlineOffset: -1 }}>
                  <Caps size={9} className="muted">{WEEKDAY_LETTERS[d]}</Caps>
                  <span style={{ width: 28, height: 28, display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: 14,
                    fontWeight: on || key === today ? 600 : 400, background: on ? 'var(--ink)' : undefined,
                    color: on ? '#fff' : allowed ? 'var(--ink)' : 'var(--line)' }}>{date.getDate()}</span>
                  <div style={{ width: '100%', height: 48 }}>{look && <LookPreview look={look} margin={0.02} />}</div>
                </button>
              )
            })}
          </div>
        ))}
      </div>
      <IconButton icon="forward" label="Next week" onClick={() => go(week + 1)} />
    </div>
  )
}

/** "‹  DECEMBER 2026  ›" with 44 point arrows. */
export function MonthHeader({ month, onShift, atStart, onTitle }: {
  month: Date; onShift: (n: number) => void; atStart?: boolean; onTitle?: () => void
}) {
  return (
    <div style={{ display: 'flex', alignItems: 'center' }}>
      <IconButton icon="back" label="Previous month" disabled={atStart} onClick={() => onShift(-1)} />
      <div style={{ flex: 1, textAlign: 'center' }}>
        <button onClick={onTitle} disabled={!onTitle} style={{ minHeight: 44, padding: '0 12px' }}>
          <Caps size={11} weight={600}>{monthYear(month)}</Caps>
        </button>
      </div>
      <IconButton icon="forward" label="Next month" onClick={() => onShift(1)} />
    </div>
  )
}

/** A small month to pick a day in. Planned days carry a small square. */
export function MonthPicker({ value, onChange, skipLookId }: { value: string | null; onChange: (d: string | null) => void; skipLookId?: string }) {
  const s = useStore()
  const joined = s.snap.settings.joinedOn
  const [month, setMonth] = useState(monthStart(value ? parseDay(value) : new Date()))
  const planned = looksByDay(s.snap.looks.filter((l) => l.id !== skipLookId))
  const atStart = month <= monthStart(parseDay(joined))
  const today = todayKey()
  const startX = useRef<number | null>(null)
  const shift = (n: number) => { if (n < 0 && atStart) return; setMonth(addMonths(month, n)) }
  return (
    <div onPointerDown={(e) => { startX.current = e.clientX }}
      onPointerUp={(e) => { if (startX.current != null && Math.abs(e.clientX - startX.current) > 60) shift(e.clientX < startX.current ? 1 : -1); startX.current = null }}>
      <MonthHeader month={month} onShift={shift} atStart={atStart} />
      <WeekdayLetters pad={0} />
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(7, 1fr)', rowGap: 2 }}>
        {monthCells(month).map((d, i) => {
          if (!d) return <span key={i} style={{ height: 44 }} />
          const key = dayKey(d)
          const on = key === value
          const allowed = key >= joined
          return (
            <button key={i} disabled={!allowed} onClick={() => onChange(on ? null : key)}
              style={{ height: 44, display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
              <span style={{ position: 'relative', width: 40, height: 40, display: 'flex', alignItems: 'center', justifyContent: 'center',
                fontSize: 14, fontWeight: key === today ? 600 : 400, background: on ? 'var(--ink)' : undefined,
                color: on ? '#fff' : allowed ? 'var(--ink)' : 'var(--line)',
                outline: key === today && !on ? '1px solid var(--line)' : 'none' }}>
                {d.getDate()}
                {planned.has(key) && <span style={{ position: 'absolute', bottom: 5, width: 4, height: 4, background: on ? '#fff' : 'var(--ink)' }} />}
              </span>
            </button>
          )
        })}
      </div>
    </div>
  )
}

/** Pick a year with the arrows, then a month. */
export function MonthYearSheet({ open, selected, minMonth, onPick, onClose }: {
  open: boolean; selected: Date; minMonth: Date; onPick: (m: Date) => void; onClose: () => void
}) {
  const [year, setYear] = useState(selected.getFullYear())
  useEffect(() => { if (open) setYear(selected.getFullYear()) }, [open, selected])
  const now = new Date()
  const months = Array.from({ length: 12 }, (_, m) => new Date(year, m, 1))
  return (
    <Sheet open={open} onClose={onClose} height={460}>
      <div style={{ display: 'flex', alignItems: 'center', padding: '8px 8px 0' }}>
        <IconButton icon="back" label="Previous year" disabled={year <= minMonth.getFullYear()} onClick={() => setYear(year - 1)} />
        <Caps size={13} weight={600} style={{ flex: 1, textAlign: 'center' }}>{year}</Caps>
        <IconButton icon="forward" label="Next year" onClick={() => setYear(year + 1)} />
      </div>
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: 8, padding: '12px var(--gutter)', flex: 1, alignContent: 'start' }}>
        {months.map((m) => {
          const isSel = m.getFullYear() === selected.getFullYear() && m.getMonth() === selected.getMonth()
          const isNow = m.getFullYear() === now.getFullYear() && m.getMonth() === now.getMonth()
          const allowed = m >= minMonth
          return (
            <button key={m.getMonth()} disabled={!allowed} onClick={() => onPick(m)}
              style={{ height: 52, background: isSel ? 'var(--ink)' : undefined, color: isSel ? '#fff' : 'var(--ink)',
                border: `1px solid ${isNow && !isSel ? 'var(--ink)' : 'var(--line)'}`, opacity: allowed ? 1 : 0.25 }}>
              <Caps size={11} weight={isSel ? 600 : 400}>{m.toLocaleString('en-GB', { month: 'short' })}</Caps>
            </button>
          )
        })}
      </div>
      <Footer><Button kind="secondary" onClick={() => onPick(monthStart(new Date()))}>This month</Button></Footer>
    </Sheet>
  )
}
