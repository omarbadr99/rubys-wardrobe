import { useRef, useState } from 'react'
import { useStore } from '../store'
import type { Piece } from '../lib/types'
import { allCategories, categoryOf, KINDS, type CategoryDef } from '../lib/categories'
import { BarButton, Button, Caps, ChoiceSheet, Field, Footer, Sheet, TopBar } from '../ui/kit'
import { Img } from '../ui/pieces'

export interface Draft {
  category: CategoryDef
  brand: string
  isWishlist: boolean
}

export interface Entry {
  id: string
  /** A stored path, or a blob URL for pieces not saved yet. */
  path?: string
  url?: string
  draft: Draft
}

/**
 * Category, brand and wishlist for one or more pieces, one page each.
 * Used for Add details after importing, and for editing a saved piece.
 */
export function DetailsEditor({ entries, mode, onDone, onCancel, onDelete }: {
  entries: Entry[]; mode: 'new' | 'edit'
  onDone: (drafts: Record<string, Draft>) => void
  onCancel: () => void
  onDelete?: () => void
}) {
  const [drafts, setDrafts] = useState<Record<string, Draft>>(() => Object.fromEntries(entries.map((e) => [e.id, e.draft])))
  const [page, setPage] = useState(0)
  const [confirmDelete, setConfirmDelete] = useState(false)
  const pager = useRef<HTMLDivElement>(null)
  const set = (id: string, patch: Partial<Draft>) => setDrafts((d) => ({ ...d, [id]: { ...d[id], ...patch } }))

  return (
    <div className="screen cover">
      <TopBar
        left={<BarButton title={mode === 'edit' ? 'Cancel' : 'Skip'} onClick={onCancel} />}
        center={<Caps size={11} weight={600}>{entries.length > 1 ? `${page + 1} / ${entries.length}` : mode === 'edit' ? 'Edit' : 'Details'}</Caps>}
        right={onDelete ? <BarButton title="Delete" color="var(--coral)" onClick={() => setConfirmDelete(true)} /> : <span style={{ width: 44 }} />}
      />
      <div className="pager" ref={pager} style={{ flex: 1 }}
        onScroll={(e) => setPage(Math.round(e.currentTarget.scrollLeft / e.currentTarget.clientWidth))}>
        {entries.map((e) => {
          const d = drafts[e.id]
          return (
            <div key={e.id} className="scroll" style={{ display: 'flex', flexDirection: 'column' }}>
              <div style={{ height: '38vh', minHeight: 200, padding: '8px 40px', flexShrink: 0 }}>
                {e.path ? <Img path={e.path} lazy={false} /> : <img className="fit" src={e.url} alt="" />}
              </div>
              <div style={{ padding: '18px var(--gutter) 24px', display: 'flex', flexDirection: 'column', gap: 26 }}>
                <CategoryPicker value={d.category} onChange={(c) => set(e.id, { category: c })} />
                <Field label="Brand" value={d.brand} placeholder="Zara, Polène, Ganni" onChange={(v) => set(e.id, { brand: v })} />
                <label style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 14, minHeight: 44 }}>
                  <Caps size={11} weight={600}>Wishlist</Caps>
                  <Switch on={d.isWishlist} onChange={(v) => set(e.id, { isWishlist: v })} />
                </label>
              </div>
            </div>
          )
        })}
      </div>
      <Footer><Button onClick={() => onDone(drafts)}>Done</Button></Footer>
      <ChoiceSheet open={confirmDelete} onClose={() => setConfirmDelete(false)}
        title="Delete this piece?" message="It will be removed from your closet and from any looks it is in."
        choices={[
          { title: 'Delete', kind: 'destructive', action: () => { setConfirmDelete(false); onDelete?.() } },
          { title: 'Cancel', action: () => setConfirmDelete(false) },
        ]} />
    </div>
  )
}

/** Edit saved pieces (from the item view). */
export function EditPieces({ pieces, onClose, onDeleted }: { mode: 'edit'; pieces: Piece[]; onClose: () => void; onDeleted: () => void }) {
  const s = useStore()
  const entries: Entry[] = pieces.map((p) => ({
    id: p.id, path: p.imagePath,
    draft: { category: { name: categoryOf(p), kind: p.kind }, brand: p.brand, isWishlist: p.isWishlist },
  }))
  return (
    <DetailsEditor mode="edit" entries={entries} onCancel={onClose}
      onDelete={() => { s.deletePieces(pieces.map((p) => p.id)); s.say('Piece deleted'); onDeleted() }}
      onDone={(drafts) => {
        for (const p of pieces) {
          const d = drafts[p.id]
          s.updatePiece(p.id, { kind: d.category.kind, categoryName: d.category.name, brand: d.brand.trim(), isWishlist: d.isWishlist })
        }
        onClose()
      }} />
  )
}

export function Switch({ on, onChange }: { on: boolean; onChange: (v: boolean) => void }) {
  return (
    <button role="switch" aria-checked={on} onClick={() => onChange(!on)}
      style={{ width: 51, height: 31, borderRadius: 16, background: on ? 'var(--ink)' : '#e5e5ea', position: 'relative', transition: 'background 0.2s' }}>
      <span style={{ position: 'absolute', top: 2, left: on ? 22 : 2, width: 27, height: 27, borderRadius: '50%', background: '#fff', boxShadow: '0 2px 4px rgba(0,0,0,0.2)', transition: 'left 0.2s' }} />
    </button>
  )
}

/** Every category as a chip, plus "+ New" to make her own. */
function CategoryPicker({ value, onChange }: { value: CategoryDef; onChange: (c: CategoryDef) => void }) {
  const s = useStore()
  const [creating, setCreating] = useState(false)
  const all = allCategories(s.snap.categories)
  const list = all.some((c) => c.name === value.name) ? all : [...all, value]
  return (
    <div>
      <Caps className="muted">Category</Caps>
      <div className="hscroll" style={{ display: 'flex', gap: 8, marginTop: 10, paddingBottom: 2 }}>
        {list.map((c) => (
          <button key={c.name} className={`chip caps ${c.name === value.name ? 'on' : ''}`} onClick={() => onChange(c)}>{c.name}</button>
        ))}
        <button className="chip caps" onClick={() => setCreating(true)}>+ New</button>
      </div>
      <NewCategorySheet open={creating} onClose={() => setCreating(false)} onCreate={(c) => { setCreating(false); onChange(c) }} />
    </div>
  )
}

function NewCategorySheet({ open, onClose, onCreate }: { open: boolean; onClose: () => void; onCreate: (c: CategoryDef) => void }) {
  const s = useStore()
  const [name, setName] = useState('')
  const [kind, setKind] = useState<CategoryDef['kind']>('top')
  return (
    <Sheet open={open} onClose={onClose} height={360}>
      <div style={{ padding: '14px var(--gutter)', display: 'flex', flexDirection: 'column', gap: 22, flex: 1 }}>
        <Caps size={11} weight={600} style={{ textAlign: 'center' }}>New category</Caps>
        <Field label="Name" value={name} onChange={setName} placeholder="Linen" autoFocus />
        <div>
          <Caps className="muted">Where it goes on the canvas</Caps>
          <div className="hscroll" style={{ display: 'flex', gap: 8, marginTop: 10 }}>
            {KINDS.map((k) => (
              <button key={k.kind} className={`chip caps ${kind === k.kind ? 'on' : ''}`} onClick={() => setKind(k.kind)}>{k.label}</button>
            ))}
          </div>
        </div>
      </div>
      <Footer>
        <Button disabled={!name.trim()} onClick={async () => {
          const c = await s.addCategory(name.trim(), kind)
          setName('')
          onCreate({ name: c.name, kind: c.kind })
        }}>Create</Button>
      </Footer>
    </Sheet>
  )
}
