import { CSSProperties, ReactNode, useRef, useState } from 'react'
import type { Look, Piece } from '../lib/types'
import { css, type RGB } from '../lib/color'
import { outfitFrame, ASPECT, fit } from '../lib/canvas'
import { stopAt, type PaletteStop } from '../lib/palette'
import { useStore } from '../store'
import { Caps, useSize } from './kit'
import { Icon } from './icons'

/** A stored cutout. */
export function Img({ path, style, className = 'fit', lazy = true }: {
  path: string; style?: CSSProperties; className?: string; lazy?: boolean
}) {
  const { url } = useStore()
  const src = url(path)
  if (!src) return <div className={className} style={{ background: 'var(--warm)', ...style }} />
  return <img className={className} src={src} alt="" draggable={false} loading={lazy ? 'lazy' : 'eager'} decoding="async" style={style} />
}

/** One piece in a grid: the cutout, a check when chosen, a caption only for wishlist pieces. */
export function Tile({ piece, checked, onClick }: { piece: Piece; checked?: boolean; onClick?: () => void }) {
  return (
    <button className="tile" onClick={onClick}>
      <div className="pic"><Img path={piece.thumbPath} /></div>
      {checked && <span className="check"><Icon name="check" size={12} stroke={2.4} /></span>}
      <Caps className="caption">{piece.isWishlist ? 'Wishlist' : '\u00a0'}</Caps>
    </button>
  )
}

/**
 * A saved look as she styled it: same places and relative sizes, zoomed so
 * the outfit itself fills the space.
 */
export function LookPreview({ look, margin = 0.06, style }: { look: Look; margin?: number; style?: CSSProperties }) {
  const { piece } = useStore()
  const [ref, size] = useSize<HTMLDivElement>()
  const pieces = look.pieces.filter((p) => piece(p.pieceId))
  const frame = outfitFrame(pieces, size, margin)
  return (
    <div ref={ref} style={{ position: 'relative', width: '100%', height: '100%', ...style }}>
      {size.width > 0 && pieces.map((p) => {
        const pt = frame.point(p.x, p.y)
        const side = frame.side * p.scale
        return (
          <div key={p.pieceId + p.ord} style={{ position: 'absolute', left: pt.x - side / 2, top: pt.y - side / 2, width: side, height: side }}>
            <Img path={piece(p.pieceId)!.thumbPath} />
          </div>
        )
      })}
    </div>
  )
}

/** A faint flat lay (top, trousers, shoes, bag) for empty canvases and days. */
export function OutfitSilhouette({ opacity = 0.07 }: { opacity?: number }) {
  const [ref, space] = useSize<HTMLDivElement>()
  const box = fit(space.width, space.height)
  return (
    <div ref={ref} style={{ position: 'absolute', inset: 0, display: 'flex', alignItems: 'center', justifyContent: 'center', pointerEvents: 'none' }}>
      {box.width > 0 && (
        <svg width={box.width} height={box.height} viewBox={`0 0 100 ${100 / ASPECT}`} style={{ opacity }}>
          <g fill="var(--ink)">
            {/* top */}
            <path d="M38 22 L30 26 L22 34 L27 41 L32 37 L32 52 L68 52 L68 37 L73 41 L78 34 L70 26 L62 22 Q50 30 38 22 Z" />
            {/* trousers */}
            <path d="M37 60 L63 60 L66 118 L54 118 L50 76 L46 118 L34 118 Z" />
            {/* shoe */}
            <path d="M16 142 L16 132 L22 132 L26 138 L36 141 L36 145 L16 145 Z" />
            {/* bag */}
            <path d="M66 132 L84 132 L86 150 L64 150 Z M70 132 Q75 122 80 132 L78 132 Q75 126 72 132 Z" />
          </g>
        </svg>
      )}
    </div>
  )
}

export function ColourTag({ color, onClear }: { color: RGB; onClear: () => void }) {
  return (
    <button className="colour-tag" onClick={onClear} aria-label="Clear colour">
      <span className="dot" style={{ background: css(color) }} />
      <Icon name="close" size={12} stroke={2} />
    </button>
  )
}

export function PaletteDot({ stops }: { stops: PaletteStop[] }) {
  const colours = stops.map((s) => css(s.color))
  return (
    <span className="palette-dot" style={{
      background: `conic-gradient(${[...colours, colours[0]].join(', ')})`,
      WebkitMask: 'radial-gradient(circle, transparent 5.5px, #000 6px)',
      mask: 'radial-gradient(circle, transparent 5.5px, #000 6px)',
    }} />
  )
}

/** The colour slider: a strip of her own colours; the knob shows the colour under it. */
export function PaletteSlider({ stops, value, onChange, onClose, flat }: {
  stops: PaletteStop[]; value: number; onChange: (v: number, stop: PaletteStop) => void; onClose?: () => void; flat?: boolean
}) {
  const track = useRef<HTMLDivElement>(null)
  const current = stopAt(value, stops)
  const set = (clientX: number) => {
    const r = track.current!.getBoundingClientRect()
    const v = Math.min(1, Math.max(0, (clientX - r.left - 12) / (r.width - 24)))
    const s = stopAt(v, stops)
    if (s) onChange(v, s)
  }
  return (
    <div className="slider-pill" style={flat ? { boxShadow: 'none', padding: 0, height: 44 } : undefined}>
      <div className="track" ref={track}
        onPointerDown={(e) => { (e.target as Element).setPointerCapture(e.pointerId); set(e.clientX) }}
        onPointerMove={(e) => { if (e.buttons) set(e.clientX) }}>
        <div className="bar" style={{ background: `linear-gradient(to right, ${stops.map((s) => css(s.color)).join(', ')})` }} />
        <div className="knob" style={{ left: `calc(${value} * (100% - 24px))`, background: current ? css(current.color) : 'var(--ink)' }} />
      </div>
      {onClose && (
        <button className="icon-btn" aria-label="Close colours" onClick={onClose}><Icon name="close" size={16} /></button>
      )}
    </div>
  )
}

/** A page that slid in from the right; swipe from the left edge to go back. */
export function PushedPage({ children, onBack }: { children: ReactNode; onBack: () => void }) {
  const [dx, setDx] = useState(0)
  const start = useRef<{ x: number; y: number; id: number } | null>(null)
  return (
    <div className="screen page-push"
      style={{ transform: dx ? `translateX(${dx}px)` : undefined, transition: start.current ? 'none' : 'transform 0.25s', zIndex: 10 }}
      onPointerDown={(e) => {
        if (e.clientX < 24) {
          start.current = { x: e.clientX, y: e.clientY, id: e.pointerId }
          ;(e.currentTarget as Element).setPointerCapture(e.pointerId)
        }
      }}
      onPointerMove={(e) => { if (start.current) setDx(Math.max(0, e.clientX - start.current.x)) }}
      onPointerUp={(e) => {
        if (!start.current) return
        const width = (e.currentTarget as HTMLElement).clientWidth
        start.current = null
        if (dx > width / 3) { setDx(width); window.setTimeout(onBack, 200) } else setDx(0)
      }}
      onPointerCancel={() => { start.current = null; setDx(0) }}>
      {children}
    </div>
  )
}
