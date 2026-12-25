import { useMemo, useRef, useState } from 'react'
import { useStore, type CanvasRequest } from '../store'
import type { Piece } from '../lib/types'
import { categoriesInUse, categoryOf, matches } from '../lib/categories'
import { fit, MAX_SCALE, MIN_SCALE, PIECE_SHARE, slot } from '../lib/canvas'
import { parseDay, shortWeekday } from '../lib/dates'
import { Icon } from '../ui/icons'
import { BarButton, Button, Caps, ChoiceSheet, Field, Footer, IconButton, Sheet, TabRow, TopBar, useSize } from '../ui/kit'
import { Img, OutfitSilhouette, Tile } from '../ui/pieces'
import { MonthPicker, WeekStrip } from '../ui/dates'

interface Placed {
  key: string
  pieceId: string
  x: number
  y: number
  scale: number
}

const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v))
const same = (a: Placed[], b: Placed[]) => JSON.stringify(a) === JSON.stringify(b)

/**
 * The Freeform-like canvas. Tap a piece to select it: corner handles resize
 * it (pinch works too) and a bar offers Replace and Delete. Drag to move.
 */
export function Canvas({ request }: { request: CanvasRequest }) {
  const s = useStore()
  const editing = request.editLookId ? s.snap.looks.find((l) => l.id === request.editLookId) : undefined
  const initial = useMemo<Placed[]>(() => {
    if (editing) return editing.pieces.map((p) => ({ key: crypto.randomUUID(), pieceId: p.pieceId, x: p.x, y: p.y, scale: p.scale }))
    const start = request.startPieceId ? s.piece(request.startPieceId) : undefined
    return start ? [{ key: crypto.randomUUID(), pieceId: start.id, ...slot(start.kind), scale: 1 }] : []
  }, []) // eslint-disable-line react-hooks/exhaustive-deps
  const [placed, setPlaced] = useState<Placed[]>(initial)
  const [selected, setSelected] = useState<string | null>(null)
  const [picker, setPicker] = useState<{ replaceKey?: string } | null>(null)
  const [saving, setSaving] = useState(false)
  const [confirmClose, setConfirmClose] = useState(false)
  const [lookbookId, setLookbookId] = useState<string | null>(editing?.lookbookId ?? null)
  const [day, setDay] = useState<string | null>(editing?.day ?? request.day ?? null)
  const [area, areaSize] = useSize<HTMLDivElement>()
  const board = fit(areaSize.width, areaSize.height)
  const side = board.width * PIECE_SHARE
  const boardRef = useRef<HTMLDivElement>(null)
  const gesture = useRef<{
    mode: 'move' | 'resize' | 'pinch'; key: string; startX: number; startY: number; px: number; py: number
    scale: number; dist?: number; moved?: boolean
  } | null>(null)
  const pointers = useRef(new Map<number, { x: number; y: number }>())
  const saveTitle = editing ? 'Update' : 'Save'

  const update = (key: string, patch: Partial<Placed>) =>
    setPlaced((ps) => ps.map((p) => (p.key === key ? { ...p, ...patch } : p)))

  const local = (e: { clientX: number; clientY: number }) => {
    const r = boardRef.current!.getBoundingClientRect()
    return { x: e.clientX - r.left, y: e.clientY - r.top }
  }

  const add = (piece: Piece) => {
    let pt = slot(piece.kind)
    while (placed.some((p) => Math.abs(p.x - pt.x) < 0.05 && Math.abs(p.y - pt.y) < 0.05)) {
      pt = { x: Math.min(0.85, pt.x + 0.07), y: Math.min(0.85, pt.y + 0.06) }
    }
    setPlaced((ps) => [...ps, { key: crypto.randomUUID(), pieceId: piece.id, ...pt, scale: 1 }])
  }

  /** Pieces to shuffle with: the same category, or the same kind when it has nothing else. */
  const swapOptions = (p: Piece) => {
    const same = s.snap.pieces.filter((x) => categoryOf(x) === categoryOf(p))
    return same.length > 1 ? same : s.snap.pieces.filter((x) => x.kind === p.kind)
  }

  const shuffle = () => {
    setPlaced((ps) => ps.map((p) => {
      const piece = s.piece(p.pieceId)
      if (!piece) return p
      const options = swapOptions(piece).filter((x) => x.id !== piece.id)
      return options.length ? { ...p, pieceId: options[Math.floor(Math.random() * options.length)].id } : p
    }))
  }

  const onPieceDown = (e: React.PointerEvent, p: Placed) => {
    e.stopPropagation()
    boardRef.current!.setPointerCapture(e.pointerId)
    pointers.current.set(e.pointerId, local(e))
    if (pointers.current.size === 2 && gesture.current) {
      const [a, b] = [...pointers.current.values()]
      gesture.current = { ...gesture.current, mode: 'pinch', dist: Math.hypot(a.x - b.x, a.y - b.y), scale: p.scale }
      return
    }
    const pt = local(e)
    gesture.current = { mode: 'move', key: p.key, startX: pt.x, startY: pt.y, px: p.x, py: p.y, scale: p.scale }
  }

  const onHandleDown = (e: React.PointerEvent, p: Placed) => {
    e.stopPropagation()
    boardRef.current!.setPointerCapture(e.pointerId)
    const pt = local(e)
    gesture.current = { mode: 'resize', key: p.key, startX: pt.x, startY: pt.y, px: p.x, py: p.y, scale: p.scale }
  }

  const onBoardDown = (e: React.PointerEvent) => {
    pointers.current.set(e.pointerId, local(e))
    if (gesture.current && pointers.current.size === 2) {
      const [a, b] = [...pointers.current.values()]
      const p = placed.find((x) => x.key === gesture.current!.key)
      gesture.current = { ...gesture.current, mode: 'pinch', dist: Math.hypot(a.x - b.x, a.y - b.y), scale: p?.scale ?? 1 }
    }
  }

  const onMove = (e: React.PointerEvent) => {
    if (!pointers.current.has(e.pointerId)) return
    const pt = local(e)
    pointers.current.set(e.pointerId, pt)
    const g = gesture.current
    if (!g) return
    if (g.mode === 'pinch' && pointers.current.size >= 2 && g.dist) {
      const [a, b] = [...pointers.current.values()]
      update(g.key, { scale: clamp(g.scale * (Math.hypot(a.x - b.x, a.y - b.y) / g.dist), MIN_SCALE, MAX_SCALE) })
      g.moved = true
    } else if (g.mode === 'resize') {
      const cx = g.px * board.width, cy = g.py * board.height
      const d0 = Math.hypot(g.startX - cx, g.startY - cy)
      if (d0 > 4) update(g.key, { scale: clamp(g.scale * (Math.hypot(pt.x - cx, pt.y - cy) / d0), MIN_SCALE, MAX_SCALE) })
      g.moved = true
    } else if (g.mode === 'move') {
      const dx = pt.x - g.startX, dy = pt.y - g.startY
      if (!g.moved && Math.hypot(dx, dy) < 4) return
      if (!g.moved) {
        // The piece being dragged comes to the top.
        setPlaced((ps) => [...ps.filter((x) => x.key !== g.key), ps.find((x) => x.key === g.key)!])
        setSelected(g.key)
      }
      g.moved = true
      update(g.key, { x: clamp(g.px + dx / board.width, 0.05, 0.95), y: clamp(g.py + dy / board.height, 0.05, 0.95) })
    }
  }

  const onUp = (e: React.PointerEvent) => {
    pointers.current.delete(e.pointerId)
    const g = gesture.current
    if (pointers.current.size > 0) return
    if (g && !g.moved && g.mode === 'move') setSelected(g.key)
    else if (!g) setSelected(null)
    gesture.current = null
  }

  const close = () => (placed.length && !same(placed, initial) ? setConfirmClose(true) : s.openCanvas(null))

  const save = async () => {
    setSaving(false)
    const { replaced } = await s.saveLook({
      id: editing?.id, lookbookId, day,
      pieces: placed.map((p, ord) => ({ pieceId: p.pieceId, x: p.x, y: p.y, scale: p.scale, ord })),
    })
    s.openCanvas(null)
    s.say(replaced ? 'Look replaced' : editing ? 'Look updated' : 'Look saved')
  }

  const sel = placed.find((p) => p.key === selected)

  return (
    <div className="screen cover">
      <TopBar
        left={<IconButton icon="close" label="Close" onClick={close} />}
        center={<IconButton icon="shuffle" label="Shuffle" onClick={shuffle} disabled={!placed.length} />}
        right={<BarButton title={saveTitle} strong color="var(--ink)" disabled={!placed.length} onClick={() => setSaving(true)} />}
      />
      <div ref={area} style={{ flex: 1, minHeight: 0, display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
        <div ref={boardRef} style={{ position: 'relative', width: board.width, height: board.height, touchAction: 'none' }}
          onPointerDown={onBoardDown} onPointerMove={onMove} onPointerUp={onUp} onPointerCancel={onUp}>
          {!placed.length && (
            <>
              <OutfitSilhouette opacity={0.07} />
              <Caps className="muted" style={{ position: 'absolute', left: 0, right: 0, bottom: 8, textAlign: 'center' }}>Tap + to add a piece</Caps>
            </>
          )}
          {placed.map((p) => {
            const piece = s.piece(p.pieceId)
            if (!piece) return null
            const size = side * p.scale
            return (
              <div key={p.key} onPointerDown={(e) => onPieceDown(e, p)}
                style={{ position: 'absolute', left: p.x * board.width - size / 2, top: p.y * board.height - size / 2, width: size, height: size }}>
                <Img path={piece.thumbPath} lazy={false} />
              </div>
            )
          })}
          {sel && <Selection p={sel} size={side * sel.scale} board={board}
            onHandleDown={(e) => onHandleDown(e, sel)}
            onReplace={() => setPicker({ replaceKey: sel.key })}
            onDelete={() => { setPlaced((ps) => ps.filter((x) => x.key !== sel.key)); setSelected(null) }} />}
        </div>
      </div>
      <div style={{ display: 'flex', justifyContent: 'center', padding: '8px 0 calc(12px + var(--safe-bottom))' }}>
        <button aria-label="Add a piece" onClick={() => setPicker({})}
          style={{ width: 52, height: 52, background: 'var(--ink)', color: '#fff', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
          <Icon name="plus" size={22} stroke={1.6} />
        </button>
      </div>

      <PiecePickerSheet open={!!picker} onClose={() => setPicker(null)}
        startCategory={picker?.replaceKey ? categoryOf(s.piece(placed.find((p) => p.key === picker.replaceKey)!.pieceId)!) : null}
        currentId={picker?.replaceKey ? placed.find((p) => p.key === picker.replaceKey)?.pieceId : undefined}
        onPick={(piece) => {
          if (picker?.replaceKey) update(picker.replaceKey, { pieceId: piece.id }); else add(piece)
          setPicker(null)
        }} />

      <SaveLookSheet open={saving} onClose={() => setSaving(false)} saveTitle={saveTitle} skipLookId={editing?.id}
        lookbookId={lookbookId} setLookbookId={setLookbookId} day={day} setDay={setDay} onSave={save} />

      <ChoiceSheet open={confirmClose} onClose={() => setConfirmClose(false)}
        title={editing ? 'Save your changes?' : 'Save this look?'}
        message={editing ? 'If you close now, your changes will be lost.' : 'If you close now, this look will be lost.'}
        choices={[
          { title: saveTitle, kind: 'primary', action: () => { setConfirmClose(false); setSaving(true) } },
          { title: 'Discard', kind: 'destructive', action: () => s.openCanvas(null) },
          { title: 'Keep styling', action: () => setConfirmClose(false) },
        ]} />
    </div>
  )
}

/** A hairline frame with four corner handles, and a Replace / Delete bar. */
function Selection({ p, size, board, onHandleDown, onReplace, onDelete }: {
  p: Placed; size: number; board: { width: number; height: number }
  onHandleDown: (e: React.PointerEvent) => void; onReplace: () => void; onDelete: () => void
}) {
  const cx = p.x * board.width, cy = p.y * board.height
  const barAbove = cy - size / 2 - 40 > 0
  const barY = barAbove ? cy - size / 2 - 48 : cy + size / 2 + 12
  const barX = clamp(cx, 100, board.width - 100)
  return (
    <>
      <div style={{ position: 'absolute', left: cx - size / 2, top: cy - size / 2, width: size, height: size, border: '1px solid rgba(18,18,18,0.35)', pointerEvents: 'none' }} />
      {[[-1, -1], [1, -1], [-1, 1], [1, 1]].map(([dx, dy]) => (
        <div key={`${dx}${dy}`} onPointerDown={onHandleDown}
          style={{ position: 'absolute', left: cx + (dx * size) / 2 - 20, top: cy + (dy * size) / 2 - 20, width: 40, height: 40, display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
          <span style={{ width: 11, height: 11, background: '#fff', border: '1px solid var(--ink)' }} />
        </div>
      ))}
      <div onPointerDown={(e) => e.stopPropagation()}
        style={{ position: 'absolute', left: barX, top: barY, transform: 'translateX(-50%)', display: 'flex', alignItems: 'center', background: 'var(--ink)', boxShadow: '0 4px 10px rgba(0,0,0,0.15)', whiteSpace: 'nowrap', zIndex: 5 }}>
        <button onClick={onReplace} style={{ height: 36, padding: '0 16px' }}><Caps size={10} weight={600} color="#fff">Replace</Caps></button>
        <span style={{ width: 1, height: 18, background: 'rgba(255,255,255,0.25)' }} />
        <button onClick={onDelete} style={{ height: 36, padding: '0 16px' }}><Caps size={10} weight={600} color="var(--coral)">Delete</Caps></button>
      </div>
    </>
  )
}

/** Her closet as a sheet: category tabs (wishlist pieces included) and search. */
function PiecePickerSheet({ open, onClose, startCategory, currentId, onPick }: {
  open: boolean; onClose: () => void; startCategory: string | null; currentId?: string; onPick: (p: Piece) => void
}) {
  const s = useStore()
  const [category, setCategory] = useState<string | null>(null)
  const [query, setQuery] = useState('')
  const [lastOpen, setLastOpen] = useState(false)
  if (open !== lastOpen) { setLastOpen(open); if (open) { setCategory(startCategory); setQuery('') } }
  const tabs = [{ id: null as string | null, title: 'All' }, ...categoriesInUse(s.snap.pieces, s.snap.categories).map((c) => ({ id: c as string | null, title: c }))]
  const shown = s.snap.pieces.filter((p) => (category === null || categoryOf(p) === category) && matches(p, query))
  return (
    <Sheet open={open} onClose={onClose} height={currentId ? 560 : 'large'}>
      <div style={{ paddingTop: 10 }}><TabRow tabs={tabs} value={category} onChange={setCategory} /></div>
      <div className="search" style={{ marginTop: 4 }}>
        <Icon name="search" size={20} />
        <input placeholder="Search by brand or category" value={query} onChange={(e) => setQuery(e.target.value)} autoCapitalize="off" />
      </div>
      <div className="scroll">
        {!s.snap.pieces.length ? (
          <div className="empty"><Caps className="muted">Add pieces to your closet first</Caps></div>
        ) : !shown.length ? (
          <div className="empty"><Caps className="muted">Nothing matches</Caps></div>
        ) : (
          <div className="grid3" style={{ paddingBottom: 40, paddingTop: 14 }}>
            {shown.map((p) => <Tile key={p.id} piece={p} checked={p.id === currentId} onClick={() => onPick(p)} />)}
          </div>
        )}
      </div>
    </Sheet>
  )
}

/** Save: pick a lookbook (or make one) and a day. "Replace" when the day already has a look. */
function SaveLookSheet({ open, onClose, saveTitle, skipLookId, lookbookId, setLookbookId, day, setDay, onSave }: {
  open: boolean; onClose: () => void; saveTitle: string; skipLookId?: string
  lookbookId: string | null; setLookbookId: (id: string | null) => void
  day: string | null; setDay: (d: string | null) => void; onSave: () => void
}) {
  const s = useStore()
  const [expanded, setExpanded] = useState(false)
  const [picking, setPicking] = useState(false)
  const bookName = s.snap.lookbooks.find((b) => b.id === lookbookId)?.name ?? s.snap.settings.allLooksName
  const taken = !!day && s.snap.looks.some((l) => l.day === day && l.id !== skipLookId)
  return (
    <Sheet open={open} onClose={onClose} height={expanded ? 'large' : 470}>
      <div className="scroll" style={{ padding: '20px var(--gutter) 12px', display: 'flex', flexDirection: 'column', gap: 22 }}>
        <div>
          <Caps className="muted">Lookbook</Caps>
          <button onClick={() => setPicking(true)} style={{ width: '100%', display: 'flex', alignItems: 'center', borderBottom: '1px solid var(--ink)', paddingTop: 4 }}>
            <span style={{ flex: 1, textAlign: 'left', fontSize: 17 }}>{bookName}</span>
            <span className="icon-btn" style={{ justifyContent: 'flex-end' }}><Icon name="down" /></span>
          </button>
        </div>
        <div>
          <button onClick={() => setExpanded((v) => !v)} style={{ width: '100%', display: 'flex', alignItems: 'center' }}>
            <Caps className="muted" style={{ flex: 1, textAlign: 'left' }}>Day</Caps>
            {day && <Caps size={10} weight={600}>{shortWeekday(parseDay(day))}</Caps>}
            <span className="icon-btn" style={{ justifyContent: 'flex-end' }}><Icon name={expanded ? 'up' : 'down'} /></span>
          </button>
          {expanded ? <MonthPicker value={day} onChange={setDay} skipLookId={skipLookId} />
            : <WeekStrip value={day} onChange={setDay} skipLookId={skipLookId} />}
        </div>
      </div>
      <Footer><Button onClick={onSave}>{taken ? 'Replace' : saveTitle}</Button></Footer>
      <LookbookPickerSheet open={picking} onClose={() => setPicking(false)} value={lookbookId}
        onChange={(id) => { setLookbookId(id); setPicking(false) }} />
    </Sheet>
  )
}

/** Choose a lookbook, or make a new one. */
function LookbookPickerSheet({ open, onClose, value, onChange }: {
  open: boolean; onClose: () => void; value: string | null; onChange: (id: string | null) => void
}) {
  const s = useStore()
  const [creating, setCreating] = useState(false)
  const [name, setName] = useState('')
  const count = (id: string | null) => (id ? s.snap.looks.filter((l) => l.lookbookId === id).length : s.snap.looks.length)
  const row = (id: string | null, title: string, detail: string) => (
    <button key={id ?? 'all'} onClick={() => onChange(id)}
      style={{ width: '100%', display: 'flex', alignItems: 'center', gap: 14, padding: '14px 0', borderBottom: '1px solid var(--line)', textAlign: 'left' }}>
      <span style={{ flex: 1 }}>
        <span style={{ display: 'block', fontSize: 15 }}>{title}</span>
        <Caps className="muted">{detail}</Caps>
      </span>
      {value === id && <Icon name="check" size={18} />}
    </button>
  )
  return (
    <Sheet open={open} onClose={() => { setCreating(false); onClose() }} height={creating ? 320 : 'medium'}>
      <Caps size={11} weight={600} style={{ textAlign: 'center', padding: '14px 0' }}>{creating ? 'New lookbook' : 'Lookbook'}</Caps>
      {creating ? (
        <>
          <div style={{ padding: '0 var(--gutter)', flex: 1, display: 'flex', flexDirection: 'column', gap: 18 }}>
            <Field label="Name" value={name} onChange={setName} placeholder="Paris in spring" autoFocus />
            <Caps className="muted">It will show under Looks, in Lookbooks</Caps>
          </div>
          <Footer>
            <Button kind="secondary" onClick={() => setCreating(false)}>Back</Button>
            <Button disabled={!name.trim()} onClick={async () => {
              const b = await s.addLookbook(name.trim()); setName(''); setCreating(false); onChange(b.id)
            }}>Create</Button>
          </Footer>
        </>
      ) : (
        <div className="scroll" style={{ padding: '0 var(--gutter) 24px' }}>
          {row(null, s.snap.settings.allLooksName, 'Every look is kept here')}
          {s.snap.lookbooks.map((b) => row(b.id, b.name, `${count(b.id)} ${count(b.id) === 1 ? 'look' : 'looks'}`))}
          <button onClick={() => setCreating(true)} style={{ display: 'flex', alignItems: 'center', gap: 10, padding: '18px 0', width: '100%' }}>
            <Icon name="plus" size={16} /><Caps size={10} weight={600}>New lookbook</Caps>
          </button>
        </div>
      )}
    </Sheet>
  )
}
