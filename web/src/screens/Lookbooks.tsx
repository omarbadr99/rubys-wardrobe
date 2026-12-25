import { useEffect, useRef, useState } from 'react'
import { useStore } from '../store'
import type { Look } from '../lib/types'
import { bookOrder } from '../lib/wear'
import { dayMonth, dayMonthLong, parseDay } from '../lib/dates'
import { Icon } from '../ui/icons'
import { Button, Caps, Field, Footer, IconButton, PageDots, Sheet, TopBar } from '../ui/kit'
import { LookPreview, PushedPage } from '../ui/pieces'
import { shareLook } from '../ui/share'

/** All my looks first (every look is in it), then her own lookbooks. */
export function LookbooksTab() {
  const s = useStore()
  const { looks, lookbooks, settings } = s.snap
  const books = lookbooks
    .map((b) => ({ id: b.id as string | null, name: b.name, looks: bookOrder(looks.filter((l) => l.lookbookId === b.id)) }))
    .filter((b) => b.looks.length)
  if (!looks.length) {
    return (
      <div className="empty">
        <h2 className="display" style={{ fontSize: 32, margin: 0 }}>Lookbooks</h2>
        <p className="muted" style={{ fontSize: 14, margin: 0 }}>
          Every look you save lands in {settings.allLooksName}. Choose a lookbook when you save to group looks, like a trip.
        </p>
      </div>
    )
  }
  const all = [{ id: null, name: settings.allLooksName, looks: bookOrder(looks) }, ...books]
  return (
    <div className="scroll" style={{ padding: '16px var(--gutter) 140px', display: 'flex', flexDirection: 'column', gap: 40 }}>
      {all.map((b, i) => (
        <button key={b.id ?? 'all'} onClick={() => s.push({ name: 'lookbook', lookbookId: b.id })} style={{ textAlign: 'left' }}>
          <div style={{ height: 360, background: 'var(--warm)', padding: 28 }}>
            {b.looks.length > 0 && <LookPreview look={b.looks[b.looks.length - 1]} />}
          </div>
          <div style={{ display: 'flex', alignItems: 'baseline', gap: 12, marginTop: 14 }}>
            <Caps className="muted">{String(i + 1).padStart(2, '0')}</Caps>
            <span className="display" style={{ fontSize: 26, flex: 1, whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>{b.name}</span>
            <Caps className="muted">{b.looks.length} {b.looks.length === 1 ? 'look' : 'looks'}</Caps>
          </div>
        </button>
      ))}
    </div>
  )
}

/**
 * A lookbook as spreads (one look per page, swipe) or a two-column grid of
 * every look. Tap the name to rename it.
 */
export function LookbookPage({ lookbookId }: { lookbookId: string | null }) {
  const s = useStore()
  const book = s.snap.lookbooks.find((b) => b.id === lookbookId)
  const title = book?.name ?? s.snap.settings.allLooksName
  const looks: Look[] = bookOrder(lookbookId ? s.snap.looks.filter((l) => l.lookbookId === lookbookId) : s.snap.looks)
  const [grid, setGrid] = useState(() => localStorage.getItem('lookbookGrid') === '1')
  const [page, setPage] = useState(0)
  const [renaming, setRenaming] = useState(false)
  const [name, setName] = useState(title)
  const pager = useRef<HTMLDivElement>(null)

  useEffect(() => { try { localStorage.setItem('lookbookGrid', grid ? '1' : '0') } catch { /* private mode */ } }, [grid])
  useEffect(() => {
    if (!grid && pager.current) pager.current.scrollLeft = page * pager.current.clientWidth
  }, [grid]) // eslint-disable-line react-hooks/exhaustive-deps

  return (
    <PushedPage onBack={s.pop}>
      <TopBar
        left={<IconButton icon="back" label="Back" onClick={s.pop} />}
        center={
          <button onClick={() => { setName(title); setRenaming(true) }} aria-label={`Rename ${title}`}
            style={{ minHeight: 44, display: 'flex', alignItems: 'center', gap: 6, maxWidth: 'calc(100vw - 200px)' }}>
            <Caps size={11} weight={600} style={{ whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>{title}</Caps>
            <span className="muted"><Icon name="pencil" size={13} /></span>
          </button>
        }
        right={
          <>
            <IconButton icon={grid ? 'page' : 'grid'} label={grid ? 'Show one look at a time' : 'Show all looks'} onClick={() => setGrid(!grid)} />
            {!grid && looks[page] ? <IconButton icon="share" label="Share look" onClick={() => shareLook(looks[page], s.piece, s.url)} /> : <span style={{ width: 44 }} />}
          </>
        }
      />
      {!looks.length ? (
        <div className="empty"><Caps className="muted">No looks yet</Caps></div>
      ) : grid ? (
        <div className="scroll">
          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '20px 12px', padding: '12px var(--gutter) 40px' }}>
            {looks.map((l, i) => (
              <button key={l.id} onClick={() => { setPage(i); setGrid(false) }} style={{ textAlign: 'left' }}>
                <div style={{ aspectRatio: '0.75', background: 'var(--warm)', padding: 14 }}><LookPreview look={l} /></div>
                <div style={{ display: 'flex', marginTop: 8 }}>
                  <Caps size={10} weight={600} style={{ flex: 1 }}>Look {String(i + 1).padStart(2, '0')}</Caps>
                  {l.day && <Caps size={9} className="muted">{dayMonth(parseDay(l.day))}</Caps>}
                </div>
              </button>
            ))}
          </div>
        </div>
      ) : (
        <>
          <div className="pager" ref={pager} style={{ flex: 1, minHeight: 0 }}
            onScroll={(e) => setPage(Math.round(e.currentTarget.scrollLeft / e.currentTarget.clientWidth))}>
            {looks.map((l, i) => (
              <div key={l.id} style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 8, padding: '12px var(--gutter) 0' }}>
                <span className="display" style={{ fontSize: 34 }}>Look {String(i + 1).padStart(2, '0')}</span>
                <Caps className="muted">{l.day ? dayMonthLong(parseDay(l.day)) : '\u00a0'}</Caps>
                <div style={{ flex: 1, width: '100%', paddingTop: 12, minHeight: 0 }}>{Math.abs(i - page) <= 1 && <LookPreview look={l} />}</div>
              </div>
            ))}
          </div>
          <div style={{ height: 44, display: 'flex', alignItems: 'center', justifyContent: 'center', marginBottom: 'calc(8px + var(--safe-bottom))', opacity: looks.length > 1 ? 1 : 0 }}>
            <PageDots count={Math.min(looks.length, 12)} current={Math.min(page, 11)} />
          </div>
        </>
      )}
      <Sheet open={renaming} onClose={() => setRenaming(false)} height={280}>
        <div style={{ padding: '14px var(--gutter)', flex: 1, display: 'flex', flexDirection: 'column', gap: 18 }}>
          <Caps size={11} weight={600} style={{ textAlign: 'center' }}>Rename lookbook</Caps>
          <Field label="Name" value={name} onChange={setName} autoFocus />
        </div>
        <Footer>
          <Button kind="secondary" onClick={() => setRenaming(false)}>Cancel</Button>
          <Button disabled={!name.trim()} onClick={() => { s.renameLookbook(lookbookId, name.trim()); setRenaming(false) }}>Save</Button>
        </Footer>
      </Sheet>
    </PushedPage>
  )
}
