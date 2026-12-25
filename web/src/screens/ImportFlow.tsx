import { useEffect, useRef, useState } from 'react'
import { useStore } from '../store'
import { lift, warmUp, type Lifted } from '../data/lift'
import { BarButton, Button, Caps, Footer, TopBar } from '../ui/kit'
import { Icon } from '../ui/icons'
import { DetailsEditor, type Draft } from './EditPieces'

/** Opens the photo picker. Must run inside a tap, so it is a plain DOM click. */
export function pickPhotos() {
  document.getElementById('photo-input')?.click()
}

export function summary(closet: number, wishlist: number): string {
  if (!wishlist) return `${closet} added to your closet`
  if (!closet) return `${wishlist} added to your wishlist`
  return `${closet} to your closet, ${wishlist} to your wishlist`
}

/** Photos, then lifting, then the side basket, then optional details. */
export function ImportFlow({ files, onClose }: { files: File[]; onClose: () => void }) {
  const s = useStore()
  const [lifted, setLifted] = useState<Lifted[]>([])
  const [done, setDone] = useState(0)
  const [phase, setPhase] = useState<'lifting' | 'sorting' | 'details' | 'saving'>('lifting')
  const [wishlist, setWishlist] = useState<Set<string>>(new Set())
  const cancelled = useRef(false)

  useEffect(() => {
    cancelled.current = false
    if (!s.repo.demo) warmUp()
    ;(async () => {
      const out: Lifted[] = []
      for (const f of files) {
        if (cancelled.current) return
        try { out.push(await lift(f, s.repo.demo)) } catch { /* skip photos that will not open */ }
        setDone((d) => d + 1)
        setLifted([...out])
      }
      if (!cancelled.current) setPhase(out.length ? 'sorting' : 'lifting')
      if (!out.length) { s.say('Those photos could not be opened'); onClose() }
    })()
    return () => { cancelled.current = true }
  }, []) // eslint-disable-line react-hooks/exhaustive-deps

  const save = async (drafts?: Record<string, Draft>) => {
    setPhase('saving')
    let closet = 0, wish = 0
    try {
      for (const l of lifted) {
        const d = drafts?.[l.id]
        const isWishlist = d ? d.isWishlist : wishlist.has(l.id)
        const category = d?.category ?? l.category
        await s.addPiece({
          kind: category.kind, categoryName: category.name, isWishlist, brand: d?.brand.trim() ?? '',
          r: l.color.r, g: l.color.g, b: l.color.b, image: l.image, thumb: l.thumb,
        })
        if (isWishlist) wish++; else closet++
      }
      s.say(summary(closet, wish))
    } finally {
      onClose()
    }
  }

  if (phase === 'details') {
    return (
      <DetailsEditor mode="new" onCancel={() => save()} onDone={save}
        entries={lifted.map((l) => ({ id: l.id, url: l.url, draft: { category: l.category, brand: '', isWishlist: wishlist.has(l.id) } }))} />
    )
  }

  if (phase === 'sorting' || phase === 'saving') {
    return <SideBasket lifted={lifted} wishlist={wishlist} setWishlist={setWishlist} saving={phase === 'saving'}
      onCancel={onClose} onDetails={() => setPhase('details')} onSave={() => save()} />
  }

  return (
    <div className="screen cover">
      <TopBar left={<BarButton title="Cancel" onClick={() => { cancelled.current = true; onClose() }} />}
        center={<Caps size={11} weight={600}>Lifting {Math.min(done + 1, files.length)} / {files.length}</Caps>} />
      <div className="scroll">
        <div className="grid3">
          {files.map((_, i) => (
            <div key={i} className="tile">
              <div className="pic" style={{ background: lifted[i] ? undefined : 'var(--warm)', animation: lifted[i] ? undefined : 'fade 1s infinite alternate' }}>
                {lifted[i] && <img className="fit" src={lifted[i].thumbUrl} alt="" />}
              </div>
            </div>
          ))}
        </div>
      </div>
      <p className="muted" style={{ textAlign: 'center', fontSize: 12, padding: '0 32px calc(24px + var(--safe-bottom))' }}>
        Lifting each piece off its background. The first time takes a little longer.
      </p>
    </div>
  )
}

/**
 * "My closet" grid with a "My wishlist" basket on the right edge. Hold a
 * piece and drag it into the basket; tap a basket piece (or drag it out) to
 * send it back. "+ All" fills the basket.
 */
function SideBasket({ lifted, wishlist, setWishlist, saving, onCancel, onDetails, onSave }: {
  lifted: Lifted[]; wishlist: Set<string>; setWishlist: (s: Set<string>) => void; saving: boolean
  onCancel: () => void; onDetails: () => void; onSave: () => void
}) {
  const [drag, setDrag] = useState<{ id: string; x: number; y: number; fromBasket: boolean } | null>(null)
  const [over, setOver] = useState(false)
  const basket = useRef<HTMLDivElement>(null)
  const hold = useRef<{ timer: number; id: string; fromBasket: boolean; x: number; y: number } | null>(null)
  const closet = lifted.filter((l) => !wishlist.has(l.id))
  const wish = lifted.filter((l) => wishlist.has(l.id))

  const move = (id: string, toWishlist: boolean) => {
    const next = new Set(wishlist)
    if (toWishlist) next.add(id); else next.delete(id)
    setWishlist(next)
  }

  const overBasket = (x: number) => {
    const r = basket.current?.getBoundingClientRect()
    return !!r && x >= r.left - 12
  }

  const down = (e: React.PointerEvent, id: string, fromBasket: boolean) => {
    const target = e.currentTarget as HTMLElement
    const pointerId = e.pointerId
    const start = { x: e.clientX, y: e.clientY }
    // A short hold lifts the piece, so scrolling the grid still works.
    const timer = window.setTimeout(() => {
      try { target.setPointerCapture(pointerId) } catch { /* pointer already gone */ }
      navigator.vibrate?.(8)
      setDrag({ id, ...start, fromBasket })
    }, e.pointerType === 'mouse' ? 0 : 180)
    hold.current = { timer, id, fromBasket, ...start }
  }

  const moveEvt = (e: React.PointerEvent) => {
    if (drag) {
      e.preventDefault()
      setDrag({ ...drag, x: e.clientX, y: e.clientY })
      setOver(overBasket(e.clientX))
    } else if (hold.current && Math.hypot(e.clientX - hold.current.x, e.clientY - hold.current.y) > 8) {
      window.clearTimeout(hold.current.timer)
      hold.current = null
    }
  }

  const up = (e: React.PointerEvent, tapped?: () => void) => {
    if (hold.current) window.clearTimeout(hold.current.timer)
    if (drag) {
      const inBasket = overBasket(e.clientX)
      if (drag.fromBasket && !inBasket) move(drag.id, false)
      if (!drag.fromBasket && inBasket) move(drag.id, true)
      setDrag(null); setOver(false)
    } else if (hold.current && tapped) {
      tapped()
    }
    hold.current = null
  }

  const dragging = lifted.find((l) => l.id === drag?.id)

  return (
    <div className="screen cover" style={{ touchAction: drag ? 'none' : undefined }}>
      <TopBar left={<BarButton title="Cancel" onClick={onCancel} />}
        center={<Caps size={11} weight={600}>{lifted.length} {lifted.length === 1 ? 'piece' : 'pieces'}</Caps>} />
      <div style={{ flex: 1, display: 'flex', minHeight: 0 }}>
        <div className="scroll" style={{ flex: 1 }}>
          <Caps size={10} weight={600} style={{ display: 'block', padding: '6px var(--gutter) 10px' }}>My closet</Caps>
          {wishlist.size === 0 && (
            <Caps className="muted" style={{ display: 'block', padding: '0 var(--gutter) 12px' }}>Hold a piece and drag it to your wishlist</Caps>
          )}
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: '14px 8px', padding: '0 12px 24px var(--gutter)' }}>
            {closet.map((l) => (
              <div key={l.id} style={{ aspectRatio: '1', padding: 6, opacity: drag?.id === l.id ? 0.25 : 1, touchAction: 'pan-y' }}
                onPointerDown={(e) => down(e, l.id, false)} onPointerMove={moveEvt} onPointerUp={(e) => up(e)}
                onPointerCancel={() => { if (hold.current) window.clearTimeout(hold.current.timer); hold.current = null; setDrag(null) }}
                onContextMenu={(e) => e.preventDefault()}>
                <img className="fit" src={l.thumbUrl} alt="" draggable={false} />
              </div>
            ))}
          </div>
        </div>
        <div ref={basket} style={{
          width: drag ? 96 : 64, transition: 'width 0.2s, background 0.2s', flexShrink: 0,
          background: drag ? 'var(--warm-deep)' : 'var(--warm)', outline: over ? '1px solid var(--ink)' : 'none', outlineOffset: -1,
          display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 8, padding: '10px 0', overflowY: 'auto',
        }}>
          <button className="caps" style={{ fontSize: 9, fontWeight: 600, minHeight: 44, minWidth: 44 }}
            onClick={() => setWishlist(new Set(lifted.map((l) => l.id)))} aria-label="Move all to wishlist">+ All</button>
          <Caps size={9} weight={600} style={{ writingMode: 'vertical-rl', transform: 'rotate(180deg)', margin: '4px 0' }}>
            My wishlist {wish.length}
          </Caps>
          {wish.map((l) => (
            <div key={l.id} style={{ width: 48, height: 48, flexShrink: 0, opacity: drag?.id === l.id ? 0.25 : 1, touchAction: 'pan-y' }}
              onPointerDown={(e) => down(e, l.id, true)} onPointerMove={moveEvt}
              onPointerUp={(e) => up(e, () => move(l.id, false))}
              onContextMenu={(e) => e.preventDefault()}>
              <img className="fit" src={l.thumbUrl} alt="" draggable={false} />
            </div>
          ))}
        </div>
      </div>
      <Footer>
        <Button kind="secondary" onClick={onDetails} disabled={saving}>Add details</Button>
        <Button onClick={onSave} disabled={saving}>{saving ? 'Saving' : `Save ${lifted.length} ${lifted.length === 1 ? 'piece' : 'pieces'}`}</Button>
      </Footer>
      {drag && dragging && (
        <img src={dragging.thumbUrl} alt="" style={{
          position: 'fixed', left: drag.x - 50, top: drag.y - 50, width: 100, height: 100, objectFit: 'contain',
          transform: 'rotate(-6deg) scale(1.05)', filter: 'drop-shadow(0 10px 16px rgba(0,0,0,0.22))', pointerEvents: 'none', zIndex: 90,
        }} />
      )}
      {saving && <div style={{ position: 'absolute', inset: 0, background: 'rgba(255,255,255,0.5)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}><Icon name="hanger" size={28} /></div>}
    </div>
  )
}
