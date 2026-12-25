import { useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react'
import { useStore } from '../store'
import { categoryOf } from '../lib/categories'
import { dayMonth, parseDay } from '../lib/dates'
import { wearStats } from '../lib/wear'
import { Icon } from '../ui/icons'
import { Button, Caps, Footer, IconButton, TopBar } from '../ui/kit'
import { Img, PushedPage } from '../ui/pieces'
import { EditPieces } from './EditPieces'

const THUMB = 52
const GAP = 6
const STEP = THUMB + GAP

/**
 * One piece: its category in the bar, the piece as large as it can be, worn
 * details once she has worn it, and an endless strip of all her pieces. The
 * big image and the strip both swipe; the strip's centre is the piece shown.
 */
export function ItemView({ pieceId }: { pieceId: string }) {
  const s = useStore()
  const items = s.snap.pieces
  const n = items.length
  const [index, setIndex] = useState(() => n + Math.max(0, items.findIndex((p) => p.id === pieceId)))
  const [editing, setEditing] = useState(false)
  const pager = useRef<HTMLDivElement>(null)
  const strip = useRef<HTMLDivElement>(null)
  const driver = useRef<'pager' | 'strip' | null>(null)
  const current = n ? items[((index % n) + n) % n] : s.piece(pieceId)
  const stats = useMemo(() => (current ? wearStats(current.id, s.snap.looks) : null), [current, s.snap.looks])

  // Three copies of the list: when either scroller drifts into an outer copy
  // it jumps back to the middle one, so it never runs out.
  const virtual = n ? [...items, ...items, ...items] : []

  useLayoutEffect(() => {
    if (pager.current) pager.current.scrollLeft = index * pager.current.clientWidth
    if (strip.current) strip.current.scrollLeft = index * STEP
  }, []) // eslint-disable-line react-hooks/exhaustive-deps

  const recentre = (i: number) => (i < n ? i + n : i >= 2 * n ? i - n : i)

  const settle = (from: 'pager' | 'strip') => {
    const p = pager.current, st = strip.current
    if (!p) return
    let i = from === 'pager' ? Math.round(p.scrollLeft / p.clientWidth) : Math.round((st?.scrollLeft ?? 0) / STEP)
    const centred = recentre(i)
    if (centred !== i) {
      i = centred
      p.scrollLeft = i * p.clientWidth
      if (st) st.scrollLeft = i * STEP
    }
    if (from === 'pager' && st) st.scrollTo({ left: i * STEP, behavior: 'smooth' })
    if (from === 'strip') p.scrollLeft = i * p.clientWidth
    if (i !== index) {
      setIndex(i)
      navigator.vibrate?.(5)
    }
  }

  const onScroll = (from: 'pager' | 'strip') => {
    if (driver.current && driver.current !== from) return
    driver.current = from
    const el = from === 'pager' ? pager.current! : strip.current!
    window.clearTimeout((el as any)._t)
    ;(el as any)._t = window.setTimeout(() => { settle(from); driver.current = null }, 90)
  }

  const jumpTo = (id: string) => {
    const k = items.findIndex((p) => p.id === id)
    if (k < 0) return
    const i = n + k
    driver.current = 'strip'
    strip.current?.scrollTo({ left: i * STEP, behavior: 'smooth' })
  }

  useEffect(() => { if (!current) s.pop() }, [current]) // eslint-disable-line react-hooks/exhaustive-deps
  if (!current || !stats) return null

  return (
    <PushedPage onBack={s.pop}>
      <TopBar
        left={<IconButton icon="back" label="Back" onClick={s.pop} />}
        center={
          <div style={{ display: 'flex', flexDirection: 'column', gap: 4, padding: '0 52px' }}>
            <Caps size={11} weight={600}>{categoryOf(current)}</Caps>
            {current.isWishlist ? <Caps size={9} weight={500} color="var(--coral)">Wishlist</Caps>
              : current.brand ? <Caps size={9} className="muted">{current.brand}</Caps> : null}
          </div>
        }
        right={<IconButton icon="pencil" label="Edit" onClick={() => setEditing(true)} />}
      />

      <div className="pager" ref={pager} style={{ flex: 1, minHeight: 0 }} onScroll={() => onScroll('pager')}>
        {virtual.map((p, i) => (
          <div key={i} style={{ padding: '12px 16px', display: 'flex' }}>
            <Img path={p.imagePath} lazy={Math.abs(i - index) > 1} />
          </div>
        ))}
      </div>

      {stats.times > 0 && (
        <div style={{ padding: '0 0 12px' }}>
          <div style={{ display: 'flex', gap: 28, justifyContent: 'center', paddingBottom: 12 }}>
            <span><Caps size={10} weight={600}>Worn</Caps>{' '}<span className="muted" style={{ fontSize: 13 }}>{stats.times} {stats.times === 1 ? 'time' : 'times'}</span></span>
            {stats.last && <span><Caps size={10} weight={600}>Last worn</Caps>{' '}<span className="muted" style={{ fontSize: 13 }}>{dayMonth(parseDay(stats.last))}</span></span>}
          </div>
          {stats.wornWith.length > 0 && (
            <>
              <Caps className="muted" style={{ padding: '0 var(--gutter)' }}>Worn with</Caps>
              <div className="hscroll" style={{ display: 'flex', gap: 10, padding: '8px var(--gutter) 0' }}>
                {stats.wornWith.map((id) => s.piece(id)).filter(Boolean).map((p) => (
                  <button key={p!.id} style={{ width: 64, height: 64, flexShrink: 0 }} onClick={() => jumpTo(p!.id)}>
                    <Img path={p!.thumbPath} />
                  </button>
                ))}
              </div>
            </>
          )}
        </div>
      )}

      {n > 1 && (
        <div style={{ borderTop: '1px solid var(--line)' }}>
          <div ref={strip} className="hscroll" onScroll={() => onScroll('strip')}
            style={{ display: 'flex', gap: GAP, padding: '7px calc(50% - 26px)', scrollSnapType: 'x mandatory' }}>
            {virtual.map((p, i) => (
              <button key={i} onClick={() => { driver.current = 'strip'; strip.current?.scrollTo({ left: i * STEP, behavior: 'smooth' }) }}
                style={{ width: THUMB, height: THUMB, flexShrink: 0, padding: 4, scrollSnapAlign: 'center', opacity: i === index ? 1 : 0.4, transition: 'opacity 0.15s' }}>
                <Img path={p.thumbPath} />
              </button>
            ))}
          </div>
        </div>
      )}

      <Footer>
        {current.isWishlist ? (
          <>
            <Button kind="secondary" onClick={() => { s.updatePiece(current.id, { isWishlist: false }); s.say('Moved into your closet') }}>
              <Icon name="check" size={14} stroke={1.8} /> I bought it
            </Button>
            <Button onClick={() => s.openCanvas({ startPieceId: current.id })}><Icon name="plus" size={14} stroke={1.8} /> Style it</Button>
          </>
        ) : (
          <Button onClick={() => s.openCanvas({ startPieceId: current.id })}><Icon name="plus" size={14} stroke={1.8} /> Start a new look</Button>
        )}
      </Footer>

      {editing && (
        <EditPieces mode="edit" pieces={[current]} onClose={() => setEditing(false)}
          onDeleted={() => { setEditing(false); s.pop() }} />
      )}
    </PushedPage>
  )
}
