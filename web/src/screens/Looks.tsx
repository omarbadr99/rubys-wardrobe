import { useEffect, useMemo, useRef, useState } from 'react'
import { useStore } from '../store'
import type { Look } from '../lib/types'
import { addMonths, dayKey, monthCells, monthShort, monthStart, monthYear, monthsBetween, parseDay, todayKey, weekdayDayMonth, shortWeekday } from '../lib/dates'
import { looksByDay } from '../lib/wear'
import { Icon } from '../ui/icons'
import { BarButton, Button, Caps, ChoiceSheet, Footer, IconButton, Sheet, TextTab, TopBar } from '../ui/kit'
import { LookPreview, OutfitSilhouette, Tile } from '../ui/pieces'
import { MonthYearSheet, WeekdayLetters } from '../ui/dates'
import { shareLook } from '../ui/share'
import { LookbooksTab } from './Lookbooks'

type Tab = 'calendar' | 'lookbooks' | 'wishlist'

/** Calendar, lookbooks and wishlist. Settings sit behind the gear. */
export function Looks() {
  const s = useStore()
  const [tab, setTab] = useState<Tab>('calendar')
  return (
    <>
      <TopBar
        left={<span style={{ width: 44 }} />}
        center={
          <div style={{ display: 'flex', gap: 20 }}>
            <TextTab title="Calendar" on={tab === 'calendar'} onClick={() => setTab('calendar')} />
            <TextTab title="Lookbooks" on={tab === 'lookbooks'} onClick={() => setTab('lookbooks')} />
            <TextTab title="Wishlist" on={tab === 'wishlist'} onClick={() => setTab('wishlist')} />
          </div>
        }
        right={<IconButton icon="gear" label="Settings" onClick={() => s.push({ name: 'settings' })} />}
      />
      {tab === 'calendar' ? <Calendar /> : tab === 'lookbooks' ? <LookbooksTab /> : <WishlistTab />}
    </>
  )
}

/**
 * Months run one under another, from the month she joined to two years
 * ahead. The month at the top stays in the header; months below are
 * labelled short on the left. A Today button appears when today scrolls away.
 */
function Calendar() {
  const s = useStore()
  const joined = parseDay(s.snap.settings.joinedOn)
  const thisMonth = monthStart(new Date())
  const months = useMemo(() => monthsBetween(joined, addMonths(thisMonth, 24)), [s.snap.settings.joinedOn]) // eslint-disable-line react-hooks/exhaustive-deps
  const byDay = useMemo(() => looksByDay(s.snap.looks), [s.snap.looks])
  const [top, setTop] = useState(thisMonth)
  const [todayVisible, setTodayVisible] = useState(true)
  const [picking, setPicking] = useState(false)
  const [day, setDay] = useState<string | null>(null)
  const [open, setOpen] = useState<Look | null>(null)
  const scroller = useRef<HTMLDivElement>(null)
  const today = todayKey()

  const jump = (m: Date, smooth = true) => {
    const el = scroller.current?.querySelector<HTMLElement>(`[data-month="${dayKey(m)}"]`)
    if (el && scroller.current) scroller.current.scrollTo({ top: el.offsetTop, behavior: smooth ? 'smooth' : 'auto' })
  }

  useEffect(() => { jump(thisMonth, false) }, []) // eslint-disable-line react-hooks/exhaustive-deps

  const onScroll = () => {
    const el = scroller.current!
    const blocks = [...el.querySelectorAll<HTMLElement>('[data-month]')]
    // The header shows the month whose block still covers the top edge.
    const current = blocks.filter((b) => b.offsetTop <= el.scrollTop + 1).pop() ?? blocks[0]
    if (current) {
      const m = parseDay(current.dataset.month!)
      if (m.getTime() !== top.getTime()) setTop(m)
    }
    const t = el.querySelector<HTMLElement>('[data-today]')
    const visible = !!t && t.offsetTop + t.offsetHeight > el.scrollTop && t.offsetTop < el.scrollTop + el.clientHeight
    if (visible !== todayVisible) setTodayVisible(visible)
  }

  return (
    <>
      <div style={{ display: 'flex', justifyContent: 'center' }}>
        <button onClick={() => setPicking(true)} style={{ minHeight: 44, display: 'flex', alignItems: 'center', gap: 6, padding: '0 12px' }}>
          <Caps size={12} weight={600}>{monthYear(top)}</Caps><Icon name="down" size={14} stroke={1.6} />
        </button>
      </div>
      <div style={{ borderBottom: '1px solid var(--line)' }}><WeekdayLetters /></div>
      <div className="scroll" ref={scroller} onScroll={onScroll} style={{ position: 'relative', padding: '0 12px 140px' }}>
        {months.map((m) => {
          const cells = monthCells(m)
          return (
            <div key={dayKey(m)} data-month={dayKey(m)}>
              <Caps size={11} weight={600} style={{ display: 'block', padding: '22px 8px 10px' }}>{monthShort(m)}</Caps>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(7, 1fr)' }}>
                {cells.map((d, i) => {
                  const key = d ? dayKey(d) : ''
                  const look = d ? byDay.get(key) : undefined
                  const allowed = !!d && key >= s.snap.settings.joinedOn
                  return (
                    <div key={i} data-today={key === today ? '' : undefined}
                      onClick={() => d && allowed && setDay(key)}
                      style={{ aspectRatio: '1 / 1.75', borderTop: '1px solid var(--line)',
                        display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 2, cursor: allowed ? 'pointer' : 'default' }}>
                      {d && (
                        <>
                          <span style={{ marginTop: 6, width: 22, height: 22, display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: 12,
                            fontWeight: key === today ? 600 : 400, background: key === today ? 'var(--ink)' : undefined,
                            color: key === today ? '#fff' : allowed ? 'var(--ink)' : 'var(--line)' }}>{d.getDate()}</span>
                          {allowed && (
                            <div style={{ flex: 1, width: '100%', position: 'relative', padding: '0 1px 4px' }}>
                              {look && look.pieces.length ? <LookPreview look={look} margin={0.03} />
                                : <div style={{ position: 'absolute', inset: '8px 6px' }}><OutfitSilhouette opacity={0.035} /></div>}
                            </div>
                          )}
                        </>
                      )}
                    </div>
                  )
                })}
              </div>
            </div>
          )
        })}
      </div>
      {!todayVisible && (
        <button onClick={() => jump(thisMonth)} className="caps"
          style={{ position: 'absolute', left: 'var(--gutter)', bottom: 'calc(92px + var(--safe-bottom))', zIndex: 21, height: 40, padding: '0 16px',
            fontSize: 11, fontWeight: 600, background: 'var(--bg)', border: '1px solid var(--ink)', boxShadow: '0 3px 10px rgba(0,0,0,0.08)' }}>
          Today
        </button>
      )}
      <MonthYearSheet open={picking} selected={top} minMonth={monthStart(joined)} onClose={() => setPicking(false)}
        onPick={(m) => { setPicking(false); jump(m < monthStart(joined) ? monthStart(joined) : m) }} />
      <DaySheet day={day} onClose={() => setDay(null)} onOpen={(l) => { setDay(null); setOpen(l) }} />
      {open && <LookDetail look={open} onClose={() => setOpen(null)} />}
    </>
  )
}

/** Tap a day: its look as styled, or a way to plan one. */
function DaySheet({ day, onClose, onOpen }: { day: string | null; onClose: () => void; onOpen: (l: Look) => void }) {
  const s = useStore()
  const look = day ? looksByDay(s.snap.looks).get(day) : undefined
  return (
    <Sheet open={!!day} onClose={onClose} height="large">
      {day && (
        <>
          <Caps size={12} weight={600} style={{ textAlign: 'center', padding: '14px var(--gutter) 8px' }}>{weekdayDayMonth(parseDay(day))}</Caps>
          {look ? (
            <>
              <div style={{ flex: 1, padding: '8px var(--gutter)', minHeight: 0 }}><LookPreview look={look} /></div>
              <Footer>
                <Button kind="secondary" onClick={() => { onClose(); s.openCanvas({ editLookId: look.id }) }}>Change</Button>
                <Button onClick={() => onOpen(look)}>Open</Button>
              </Footer>
              <button onClick={() => { s.setLookDay(look.id, null); onClose() }}
                style={{ minHeight: 44, marginBottom: 'calc(4px + var(--safe-bottom))' }}>
                <Caps size={10} weight={500} color="var(--coral)">Remove from this day</Caps>
              </button>
            </>
          ) : (
            <>
              <div style={{ flex: 1, position: 'relative', margin: '0 var(--gutter)' }}>
                <OutfitSilhouette opacity={0.05} />
                <div style={{ position: 'absolute', inset: 0, display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                  <Caps className="muted">Nothing planned</Caps>
                </div>
              </div>
              <Footer><Button onClick={() => { onClose(); s.openCanvas({ day }) }}>Create a look</Button></Footer>
            </>
          )}
        </>
      )}
    </Sheet>
  )
}

/** A saved look, read-only. Edit opens it on the canvas, which saves with Update. */
export function LookDetail({ look, onClose }: { look: Look; onClose: () => void }) {
  const s = useStore()
  const book = s.snap.lookbooks.find((b) => b.id === look.lookbookId)
  return (
    <div className="screen cover">
      <TopBar
        left={<IconButton icon="close" label="Close" onClick={onClose} />}
        center={
          <div style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
            {look.day && <Caps size={11} weight={600}>{shortWeekday(parseDay(look.day))}</Caps>}
            <Caps size={10} className="muted">{book?.name ?? s.snap.settings.allLooksName}</Caps>
          </div>
        }
        right={<IconButton icon="share" label="Share look" onClick={() => shareLook(look, s.piece, s.url)} />}
      />
      <div style={{ flex: 1, padding: '12px var(--gutter)', minHeight: 0 }}><LookPreview look={look} /></div>
      <Footer><Button onClick={() => { onClose(); s.openCanvas({ editLookId: look.id }) }}>Edit</Button></Footer>
    </div>
  )
}

/** Wishlist pieces. Select, then Remove or Mark as bought. */
function WishlistTab() {
  const s = useStore()
  const wishlist = s.snap.pieces.filter((p) => p.isWishlist)
  const [selecting, setSelecting] = useState(false)
  const [selected, setSelected] = useState<Set<string>>(new Set())
  const [confirm, setConfirm] = useState(false)
  if (!wishlist.length) {
    return (
      <div className="empty">
        <h2 className="display" style={{ fontSize: 32, margin: 0 }}>Wishlist</h2>
        <p className="muted" style={{ fontSize: 14, margin: 0 }}>Pieces you add to your wishlist show up here.</p>
      </div>
    )
  }
  const toggle = (id: string) => { const n = new Set(selected); if (n.has(id)) n.delete(id); else n.add(id); setSelected(n) }
  const done = () => { setSelected(new Set()); setSelecting(false) }
  return (
    <>
      <div style={{ display: 'flex', justifyContent: 'flex-end', padding: '0 12px' }}>
        <BarButton title={selecting ? 'Cancel' : 'Select'} onClick={() => { setSelecting(!selecting); setSelected(new Set()) }} />
      </div>
      <div className="scroll">
        <div className="grid3" style={{ paddingBottom: selecting ? 24 : 160 }}>
          {wishlist.map((p) => (
            <Tile key={p.id} piece={p} checked={selecting && selected.has(p.id)}
              onClick={() => (selecting ? toggle(p.id) : s.push({ name: 'item', pieceId: p.id }))} />
          ))}
        </div>
      </div>
      {selecting && (
        <div style={{ paddingBottom: 70 }}>
          <Footer>
            <Button kind="secondary" disabled={!selected.size} onClick={() => setConfirm(true)}>Remove</Button>
            <Button disabled={!selected.size} onClick={async () => {
              const n = selected.size
              for (const id of selected) await s.updatePiece(id, { isWishlist: false })
              done(); s.say(n === 1 ? 'Moved into your closet' : `${n} moved into your closet`)
            }}>{selected.size ? `Mark ${selected.size} as bought` : 'Mark as bought'}</Button>
          </Footer>
        </div>
      )}
      <ChoiceSheet open={confirm} onClose={() => setConfirm(false)}
        title={selected.size === 1 ? 'Remove this piece?' : `Remove ${selected.size} pieces?`}
        message="They will be removed from your wishlist and from any looks they are in."
        choices={[
          { title: 'Remove', kind: 'destructive', action: async () => {
            const n = selected.size; setConfirm(false); await s.deletePieces([...selected]); done()
            s.say(n === 1 ? 'Piece removed' : `${n} pieces removed`)
          } },
          { title: 'Cancel', action: () => setConfirm(false) },
        ]} />
    </>
  )
}
