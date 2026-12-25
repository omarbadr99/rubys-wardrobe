import { CSSProperties, ReactNode, useEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'
import { Icon, type IconName } from './icons'

export function Caps({ children, size = 10, weight = 400, color, style, className = '' }: {
  children: ReactNode; size?: number; weight?: number; color?: string; style?: CSSProperties; className?: string
}) {
  return (
    <span className={`caps ${className}`} style={{ fontSize: size, fontWeight: weight, color, ...style }}>
      {children}
    </span>
  )
}

export function IconButton({ icon, label, onClick, disabled, size = 22, style }: {
  icon: IconName; label: string; onClick?: () => void; disabled?: boolean; size?: number; style?: CSSProperties
}) {
  return (
    <button className="icon-btn" aria-label={label} onClick={onClick} disabled={disabled} style={style}>
      <Icon name={icon} size={size} />
    </button>
  )
}

export function BarButton({ title, onClick, strong, color, disabled }: {
  title: string; onClick?: () => void; strong?: boolean; color?: string; disabled?: boolean
}) {
  return (
    <button className="bar-btn caps" onClick={onClick} disabled={disabled}
      style={{ fontWeight: strong ? 600 : 400, color: disabled ? 'var(--muted)' : color ?? 'var(--muted)' }}>
      {title}
    </button>
  )
}

export function TopBar({ left, center, right }: { left?: ReactNode; center?: ReactNode; right?: ReactNode }) {
  return (
    <div className="topbar">
      <div>{left}</div>
      <div>{center}</div>
      <div>{right}</div>
    </div>
  )
}

export function Spacer44() {
  return <span style={{ width: 44, height: 44, display: 'inline-block' }} />
}

export function Button({ children, kind = 'primary', onClick, disabled, style }: {
  children: ReactNode; kind?: 'primary' | 'secondary' | 'destructive'; onClick?: () => void; disabled?: boolean; style?: CSSProperties
}) {
  return <button className={`btn ${kind}`} onClick={onClick} disabled={disabled} style={style}>{children}</button>
}

export function Footer({ children }: { children: ReactNode }) {
  return <div className="footer">{children}</div>
}

export function TextTab({ title, on, onClick }: { title: string; on: boolean; onClick: () => void }) {
  return <button className={`tab caps ${on ? 'on' : ''}`} onClick={onClick}>{title}</button>
}

/** Underlined tabs: centred when they fit, scrolling when they don't; keeps the selected one in view. */
export function TabRow<T extends string | null>({ tabs, value, onChange, gap = 22 }: {
  tabs: Array<{ id: T; title: string }>; value: T; onChange: (v: T) => void; gap?: number
}) {
  const row = useRef<HTMLDivElement>(null)
  useEffect(() => {
    const el = row.current?.querySelector<HTMLElement>('.tab.on')
    el?.scrollIntoView({ behavior: 'smooth', inline: 'center', block: 'nearest' })
  }, [value])
  return (
    <div className="tabrow hscroll" ref={row} style={{ gap }}>
      {tabs.map((t) => (
        <TextTab key={String(t.id)} title={t.title} on={t.id === value} onClick={() => onChange(t.id)} />
      ))}
    </div>
  )
}

/** A bottom sheet with a drag handle. Drag down to close. */
export function Sheet({ open, onClose, height = 'medium', children, dim = true }: {
  open: boolean; onClose: () => void; height?: 'medium' | 'large' | number; children: ReactNode; dim?: boolean
}) {
  const [drag, setDrag] = useState(0)
  const start = useRef<number | null>(null)
  if (!open) return null
  const h = height === 'large' ? 'calc(100% - 52px)' : height === 'medium' ? '56%' : `${height}px`
  return createPortal(
    <>
      <div className="sheet-back" style={{ background: dim ? undefined : 'transparent' }} onClick={onClose} />
      <div className="sheet" role="dialog" style={{ height: h, maxHeight: 'calc(100% - 44px)', transform: `translateY(${drag}px)` }}>
        <div className="handle"
          onPointerDown={(e) => { start.current = e.clientY; (e.target as Element).setPointerCapture(e.pointerId) }}
          onPointerMove={(e) => { if (start.current != null) setDrag(Math.max(0, e.clientY - start.current)) }}
          onPointerUp={() => { if (drag > 90) onClose(); start.current = null; setDrag(0) }}
          onPointerCancel={() => { start.current = null; setDrag(0) }}
        />
        {children}
      </div>
    </>,
    document.body,
  )
}

/** A short sheet with a title, a line and stacked choices. */
export function ChoiceSheet({ open, title, message, choices, onClose }: {
  open: boolean; title: string; message?: string; onClose: () => void
  choices: Array<{ title: string; kind?: 'primary' | 'secondary' | 'destructive'; action: () => void }>
}) {
  return (
    <Sheet open={open} onClose={onClose} height={170 + choices.length * 58}>
      <div style={{ display: 'flex', flexDirection: 'column', gap: 12, padding: '18px var(--gutter) calc(16px + var(--safe-bottom))', flex: 1 }}>
        <Caps size={12} weight={600} style={{ textAlign: 'center' }}>{title}</Caps>
        {message && <p className="muted" style={{ margin: 0, fontSize: 13, textAlign: 'center' }}>{message}</p>}
        <div style={{ flex: 1 }} />
        {choices.map((c) => <Button key={c.title} kind={c.kind ?? 'secondary'} onClick={c.action} style={{ flex: '0 0 48px' }}>{c.title}</Button>)}
      </div>
    </Sheet>
  )
}

export function Field({ label, value, onChange, placeholder, autoFocus }: {
  label: string; value: string; onChange: (v: string) => void; placeholder?: string; autoFocus?: boolean
}) {
  return (
    <label className="field">
      <Caps className="muted">{label}</Caps>
      <input value={value} placeholder={placeholder} autoFocus={autoFocus} autoCapitalize="words" autoCorrect="off"
        onChange={(e) => onChange(e.target.value)} />
    </label>
  )
}

export function PageDots({ count, current }: { count: number; current: number }) {
  return (
    <div style={{ display: 'flex', gap: 7, justifyContent: 'center' }}>
      {Array.from({ length: count }, (_, i) => (
        <span key={i} style={{ width: 5, height: 5, borderRadius: '50%', background: i === current ? 'var(--ink)' : 'var(--line)' }} />
      ))}
    </div>
  )
}

/** Measures an element (for layouts that depend on their own size). */
export function useSize<T extends HTMLElement>() {
  const ref = useRef<T>(null)
  const [size, setSize] = useState({ width: 0, height: 0 })
  useEffect(() => {
    const el = ref.current
    if (!el) return
    const ro = new ResizeObserver(([e]) => setSize({ width: e.contentRect.width, height: e.contentRect.height }))
    ro.observe(el)
    return () => ro.disconnect()
  }, [])
  return [ref, size] as const
}
