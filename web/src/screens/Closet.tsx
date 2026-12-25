import { useEffect, useMemo, useRef, useState } from 'react'
import { useStore } from '../store'
import type { Piece } from '../lib/types'
import { categoriesInUse, categoryOf, matches } from '../lib/categories'
import { buildPalette, colourCompare, type PaletteStop } from '../lib/palette'
import { Icon } from '../ui/icons'
import { Button, Caps, Footer, IconButton, Sheet, TabRow, TextTab } from '../ui/kit'
import { ColourTag, PaletteDot, PaletteSlider, Tile } from '../ui/pieces'
import { pickPhotos } from './ImportFlow'

type Sort = 'newest' | 'colour'

export function Closet() {
  const s = useStore()
  const { pieces, categories } = s.snap
  const [category, setCategory] = useState<string | null>(null)
  const [query, setQuery] = useState('')
  const [colour, setColour] = useState<PaletteStop | null>(null)
  const [slider, setSlider] = useState(0.5)
  const [showSlider, setShowSlider] = useState(false)
  const [brands, setBrands] = useState<Set<string>>(new Set())
  const [sort, setSort] = useState<Sort>('newest')
  const [filters, setFilters] = useState(false)
  const pager = useRef<HTMLDivElement>(null)
  const fromScroll = useRef(false)

  const inUse = useMemo(() => categoriesInUse(pieces, categories), [pieces, categories])
  const tabs = useMemo(() => [{ id: null as string | null, title: 'All' }, ...inUse.map((c) => ({ id: c as string | null, title: c }))], [inUse])

  const filtered = (tab: string | null) =>
    pieces.filter((p) => (tab === null || categoryOf(p) === tab) && matches(p, query) && (!brands.size || brands.has(p.brand)))

  const inView = filtered(category)
  const palette = useMemo(() => buildPalette(inView.map((p) => [p.id, p] as [string, Piece])), [inView])
  const brandsInTab = [...new Set(pieces.filter((p) => category === null || categoryOf(p) === category).map((p) => p.brand.trim()).filter(Boolean))].sort()
  const filtersOn = brands.size > 0 || sort !== 'newest'

  const shown = (tab: string | null) => {
    let list = filtered(tab)
    if (tab === category && colour) list = list.filter((p) => colour.members.has(p.id))
    if (sort === 'colour') list = [...list].sort(colourCompare)
    return list
  }

  // A category that empties out falls back to All.
  useEffect(() => { if (category && !inUse.includes(category)) setCategory(null) }, [inUse, category])
  useEffect(() => { setColour(null) }, [category])

  // Tabs and pages move together: tapping a tab scrolls, swiping a page selects.
  useEffect(() => {
    const el = pager.current
    if (!el) return
    if (fromScroll.current) { fromScroll.current = false; return }
    const index = tabs.findIndex((t) => t.id === category)
    el.scrollTo({ left: index * el.clientWidth, behavior: 'smooth' })
  }, [category, tabs])

  const onPagerScroll = () => {
    const el = pager.current!
    window.clearTimeout((el as any)._t)
    ;(el as any)._t = window.setTimeout(() => {
      const index = Math.round(el.scrollLeft / el.clientWidth)
      const tab = tabs[index]
      if (tab && tab.id !== category) { fromScroll.current = true; setCategory(tab.id) }
    }, 90)
  }

  if (!s.busy && pieces.length === 0) return <EmptyCloset />

  return (
    <>
      <div className="search" style={{ marginTop: 14 }}>
        <Icon name="search" size={20} />
        <input placeholder="Search by brand or category" value={query} onChange={(e) => setQuery(e.target.value)}
          autoCapitalize="off" autoCorrect="off" enterKeyHint="search" />
        {query && (
          <button className="icon-btn" style={{ width: 32, color: 'var(--line)' }} aria-label="Clear search" onClick={() => setQuery('')}>
            <Icon name="close" size={16} stroke={2} />
          </button>
        )}
        {colour ? (
          <ColourTag color={colour.color} onClear={() => setColour(null)} />
        ) : palette.length >= 2 ? (
          <button className="icon-btn" style={{ width: 40 }} aria-label="Colour" onClick={() => setShowSlider((v) => !v)}>
            <PaletteDot stops={palette} />
          </button>
        ) : null}
        <button className="icon-btn" style={{ width: 40, position: 'relative' }} aria-label="Filters" onClick={() => setFilters(true)}>
          <Icon name="sliders" size={20} />
          {filtersOn && <span style={{ position: 'absolute', top: 10, right: 6, width: 6, height: 6, borderRadius: 3, background: 'var(--ink)' }} />}
        </button>
      </div>
      <div style={{ marginTop: 4 }}>
        <TabRow tabs={tabs} value={category} onChange={setCategory} />
      </div>

      <div className="pager" ref={pager} onScroll={onPagerScroll} style={{ flex: 1 }}>
        {tabs.map((t) => {
          const list = shown(t.id)
          return (
            <div key={String(t.id)} className="scroll">
              {list.length === 0 ? (
                <div className="empty">
                  <Caps size={11} weight={500}>Nothing matches</Caps>
                  <Caps className="muted">Try another word or colour</Caps>
                </div>
              ) : (
                <div className="grid3">
                  {list.map((p) => <Tile key={p.id} piece={p} onClick={() => s.push({ name: 'item', pieceId: p.id })} />)}
                </div>
              )}
            </div>
          )
        })}
      </div>

      {showSlider && palette.length >= 2 && (
        <div style={{ position: 'absolute', left: 24, right: 24, bottom: 'calc(96px + var(--safe-bottom))', zIndex: 21 }}>
          <PaletteSlider stops={palette} value={slider} onChange={(v, stop) => { setSlider(v); setColour(stop) }}
            onClose={() => setShowSlider(false)} />
        </div>
      )}

      <FilterSheet open={filters} onClose={() => setFilters(false)} palette={palette} brands={brandsInTab}
        colour={colour} brandFilter={brands} sort={sort}
        onApply={(c, b, so) => { setColour(c); setBrands(b); setSort(so); setFilters(false) }} />
    </>
  )
}

/** Filters: colour (her own palette), brand and order. Drafts until Apply. */
function FilterSheet({ open, onClose, palette, brands, colour, brandFilter, sort, onApply }: {
  open: boolean; onClose: () => void; palette: PaletteStop[]; brands: string[]
  colour: PaletteStop | null; brandFilter: Set<string>; sort: Sort
  onApply: (c: PaletteStop | null, b: Set<string>, s: Sort) => void
}) {
  const [c, setC] = useState(colour)
  const [b, setB] = useState(brandFilter)
  const [so, setSo] = useState(sort)
  const [v, setV] = useState(0.5)
  useEffect(() => { if (open) { setC(colour); setB(brandFilter); setSo(sort) } }, [open]) // eslint-disable-line react-hooks/exhaustive-deps

  return (
    <Sheet open={open} onClose={onClose} height="medium">
      <div className="topbar" style={{ marginTop: 0 }}>
        <div />
        <Caps size={11} weight={600}>Filters</Caps>
        <IconButton icon="close" label="Close filters" onClick={onClose} />
      </div>
      <div className="scroll" style={{ padding: '8px var(--gutter)', display: 'flex', flexDirection: 'column', gap: 24 }}>
        {palette.length >= 2 && (
          <section>
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', minHeight: 44 }}>
              <Caps className="muted">Colour</Caps>
              {c && <ColourTag color={c.color} onClear={() => setC(null)} />}
            </div>
            <PaletteSlider flat stops={palette} value={v} onChange={(nv, stop) => { setV(nv); setC(stop) }} />
          </section>
        )}
        {brands.length > 0 && (
          <section>
            <div style={{ minHeight: 44, display: 'flex', alignItems: 'center' }}><Caps className="muted">Brand</Caps></div>
            <div className="hscroll" style={{ display: 'flex', gap: 8 }}>
              {brands.map((brand) => (
                <button key={brand} className={`chip caps ${b.has(brand) ? 'on' : ''}`} onClick={() => {
                  const next = new Set(b); if (next.has(brand)) next.delete(brand); else next.add(brand); setB(next)
                }}>{brand}</button>
              ))}
            </div>
          </section>
        )}
        <section>
          <div style={{ minHeight: 44, display: 'flex', alignItems: 'center' }}><Caps className="muted">Sort by</Caps></div>
          <div style={{ display: 'flex', gap: 22 }}>
            <TextTab title="Newest" on={so === 'newest'} onClick={() => setSo('newest')} />
            <TextTab title="Colour" on={so === 'colour'} onClick={() => setSo('colour')} />
          </div>
        </section>
      </div>
      <Footer>
        <Button kind="secondary" onClick={() => { setC(null); setB(new Set()); setSo('newest') }}>Reset</Button>
        <Button onClick={() => onApply(c, b, so)}>Apply</Button>
      </Footer>
    </Sheet>
  )
}

function EmptyCloset() {
  const s = useStore()
  return (
    <div style={{ flex: 1, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 14, padding: '0 32px 80px', textAlign: 'center' }}>
      <h1 className="display" style={{ fontSize: 34, margin: 0 }}>Your closet</h1>
      <p className="muted" style={{ fontSize: 14, margin: 0 }}>Add your first pieces, or bring them over from the iPhone app.</p>
      <div style={{ display: 'flex', flexDirection: 'column', gap: 10, width: 280, marginTop: 12 }}>
        <Button onClick={pickPhotos} style={{ flex: '0 0 48px' }}><Icon name="plus" size={14} stroke={1.6} /> Add pieces</Button>
        <Button kind="secondary" onClick={() => s.push({ name: 'settings' })} style={{ flex: '0 0 48px' }}>Bring over from the app</Button>
      </div>
    </div>
  )
}
