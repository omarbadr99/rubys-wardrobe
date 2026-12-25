/** Days are stored as local YYYY-MM-DD strings. Weeks start on Monday. */

const pad = (n: number) => String(n).padStart(2, '0')

export function dayKey(d: Date): string {
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`
}

export function parseDay(key: string): Date {
  const [y, m, d] = key.split('-').map(Number)
  return new Date(y, m - 1, d)
}

export const todayKey = () => dayKey(new Date())

export function addDays(d: Date, n: number): Date {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n)
}

export function monthStart(d: Date): Date {
  return new Date(d.getFullYear(), d.getMonth(), 1)
}

export function addMonths(d: Date, n: number): Date {
  return new Date(d.getFullYear(), d.getMonth() + n, 1)
}

export const sameMonth = (a: Date, b: Date) =>
  a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth()

/** Monday of the week that holds this day. */
export function monday(d: Date): Date {
  const offset = (d.getDay() + 6) % 7
  return addDays(d, -offset)
}

export const WEEKDAY_LETTERS = ['M', 'T', 'W', 'T', 'F', 'S', 'S']

/** Leading blanks (null), then every day of the month, padded to full weeks. */
export function monthCells(month: Date): Array<Date | null> {
  const first = monthStart(month)
  const lead = (first.getDay() + 6) % 7
  const days = new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
  const cells: Array<Date | null> = Array(lead).fill(null)
  for (let i = 1; i <= days; i++) cells.push(new Date(first.getFullYear(), first.getMonth(), i))
  while (cells.length % 7) cells.push(null)
  return cells
}

export function monthsBetween(from: Date, to: Date): Date[] {
  const out: Date[] = []
  for (let m = monthStart(from); m <= to; m = addMonths(m, 1)) out.push(m)
  return out
}

const fmt = (opts: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat('en-GB', opts)
export const monthYear = (d: Date) => fmt({ month: 'long', year: 'numeric' }).format(d)
export const monthShort = (d: Date) => `${fmt({ month: 'short' }).format(d)} ${String(d.getFullYear()).slice(2)}`
export const dayMonth = (d: Date) => fmt({ day: 'numeric', month: 'short' }).format(d)
export const dayMonthLong = (d: Date) => fmt({ day: 'numeric', month: 'long', year: 'numeric' }).format(d)
export const weekdayDayMonth = (d: Date) => fmt({ weekday: 'long', day: 'numeric', month: 'long' }).format(d)
export const shortWeekday = (d: Date) => fmt({ weekday: 'short', day: 'numeric', month: 'short' }).format(d)
