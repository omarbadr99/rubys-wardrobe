import { useState } from 'react'
import { useStore } from '../store'
import { Icon } from '../ui/icons'
import { Caps } from '../ui/kit'
import { Closet } from './Closet'
import { Looks } from './Looks'
import { ItemView } from './ItemView'
import { Settings } from './Settings'
import { LookbookPage } from './Lookbooks'
import { ImportFlow, pickPhotos } from './ImportFlow'
import { Canvas } from './Canvas'

/** Tabs, pushed pages, the + menu, and the full-screen flows. */
export function Main() {
  const s = useStore()
  const [menu, setMenu] = useState(false)
  const [files, setFiles] = useState<File[] | null>(null)
  const top = s.stack[s.stack.length - 1]

  return (
    <div className="app">
      <div className="screen">{s.tab === 'closet' ? <Closet /> : <Looks />}</div>

      {s.stack.map((r, i) => {
        const key = `${i}-${r.name}`
        if (r.name === 'item') return <ItemView key={key} pieceId={r.pieceId} />
        if (r.name === 'settings') return <Settings key={key} />
        return <LookbookPage key={key} lookbookId={r.lookbookId} />
      })}

      {menu && <div className="dim" onClick={() => setMenu(false)} />}
      {!top && (
        <div className="pill-wrap">
          {menu && (
            <div className="plus-menu">
              <button onClick={() => { setMenu(false); pickPhotos() }}>
                <Icon name="hanger" size={20} /><Caps size={11} weight={500}>Add pieces</Caps>
              </button>
              <button onClick={() => { setMenu(false); s.openCanvas({}) }}>
                <Icon name="sparkles" size={20} /><Caps size={11} weight={500}>New look</Caps>
              </button>
            </div>
          )}
          <div className="pill">
            <button className={`tabicon ${s.tab === 'closet' ? 'on' : ''}`} aria-label="Closet" onClick={() => s.setTab('closet')}>
              <Icon name="hanger" />
            </button>
            <button className="plus" aria-label="Add" onClick={() => setMenu((m) => !m)}>
              <Icon name="plus" size={22} stroke={1.6} />
            </button>
            <button className={`tabicon ${s.tab === 'looks' ? 'on' : ''}`} aria-label="Looks" onClick={() => s.setTab('looks')}>
              <Icon name="calendar" />
            </button>
          </div>
        </div>
      )}

      <input id="photo-input" type="file" accept="image/*" multiple hidden
        onChange={(e) => { const list = [...(e.target.files ?? [])]; e.target.value = ''; if (list.length) setFiles(list) }} />
      {files && <ImportFlow files={files} onClose={() => setFiles(null)} />}
      {s.canvas && <Canvas request={s.canvas} />}
      {s.toast && <div className="toast caps">{s.toast}</div>}
    </div>
  )
}
