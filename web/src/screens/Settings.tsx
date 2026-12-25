import { useEffect, useState } from 'react'
import { useStore } from '../store'
import { supabase } from '../data/supabase'
import { thumbnailOf } from '../data/lift'
import { dayKey } from '../lib/dates'
import type { Kind } from '../lib/types'
import { Button, Caps, IconButton, TopBar } from '../ui/kit'
import { PushedPage } from '../ui/pieces'

/** The iPhone app's backup: data.json plus its images folder. */
interface NativeBackup {
  items: Array<{ uid: string; kind: string; categoryName: string; isWishlist: boolean; imageFile: string; r: number; g: number; b: number; brand: string; createdAt: string }>
  categories: Array<{ uid: string; name: string; kind: string; createdAt: string }>
  lookbooks: Array<{ uid: string; name: string; createdAt: string }>
  looks: Array<{ uid: string; createdAt: string; day?: string | null; lookbookID?: string | null; pieces: Array<{ itemID: string; x: number; y: number; order: number; scale?: number }> }>
}

export function Settings() {
  const s = useStore()
  const [email, setEmail] = useState<string | null>(null)
  const [progress, setProgress] = useState<string | null>(null)

  useEffect(() => { supabase?.auth.getUser().then(({ data }) => setEmail(data.user?.email ?? null)) }, [])

  /** Brings pieces, looks and lookbooks over from an iPhone app backup. */
  const bringOver = async (files: File[]) => {
    const json = files.find((f) => f.name === 'data.json')
    if (!json) { s.say('Choose data.json and the images from the backup folder'); return }
    const backup = JSON.parse(await json.text()) as NativeBackup
    const byName = new Map(files.map((f) => [f.name, f]))
    const pieceIds = new Map<string, string>()
    const bookIds = new Map<string, string>()
    const have = new Set(s.snap.categories.map((c) => c.name))
    for (const c of backup.categories) {
      if (!have.has(c.name)) await s.addCategory(c.name, c.kind as Kind)
    }
    let done = 0
    for (const item of backup.items) {
      setProgress(`Bringing over ${++done} / ${backup.items.length}`)
      const image = byName.get(item.imageFile)
      if (!image) continue
      const piece = await s.addPiece({
        kind: item.kind as Kind, categoryName: item.categoryName, isWishlist: item.isWishlist, brand: item.brand,
        r: item.r, g: item.g, b: item.b, image, thumb: await thumbnailOf(image), createdAt: item.createdAt,
      })
      pieceIds.set(item.uid, piece.id)
    }
    for (const b of backup.lookbooks) bookIds.set(b.uid, (await s.addLookbook(b.name)).id)
    for (const l of backup.looks) {
      const pieces = l.pieces.filter((p) => pieceIds.has(p.itemID))
        .map((p) => ({ pieceId: pieceIds.get(p.itemID)!, x: p.x, y: p.y, scale: p.scale ?? 1, ord: p.order }))
      if (!pieces.length) continue
      await s.saveLook({
        lookbookId: l.lookbookID ? bookIds.get(l.lookbookID) ?? null : null,
        day: l.day ? dayKey(new Date(l.day)) : null,
        pieces, createdAt: l.createdAt,
      })
    }
    setProgress(null)
    s.say(`Brought over ${pieceIds.size} pieces`)
  }

  const row = (label: string, value: React.ReactNode) => (
    <div style={{ display: 'flex', alignItems: 'center', minHeight: 52, borderBottom: '1px solid var(--line)', gap: 12 }}>
      <Caps size={10} weight={600} style={{ flex: 1 }}>{label}</Caps>
      <span className="muted" style={{ fontSize: 12 }}>{value}</span>
    </div>
  )

  return (
    <PushedPage onBack={s.pop}>
      <TopBar left={<IconButton icon="back" label="Back" onClick={s.pop} />} center={<Caps size={11} weight={600}>Settings</Caps>} />
      <div className="scroll" style={{ padding: '0 var(--gutter) 40px' }}>
        <Caps className="muted" style={{ display: 'block', padding: '18px 0 6px' }}>Account</Caps>
        {row('Signed in as', s.repo.demo ? 'Demo, nothing is saved' : email ?? '')}
        {row('Pieces', s.snap.pieces.length)}
        {row('Looks', s.snap.looks.length)}
        {!s.repo.demo && (
          <Button kind="secondary" style={{ width: '100%', flex: 'none', marginTop: 18 }} onClick={() => supabase?.auth.signOut()}>Sign out</Button>
        )}

        <Caps className="muted" style={{ display: 'block', padding: '32px 0 6px' }}>Bring over from the iPhone app</Caps>
        <p className="muted" style={{ fontSize: 13, lineHeight: 1.5, margin: '6px 0 16px' }}>
          In the iPhone app, open Settings and tap Back up now. Then here, choose the newest Wardrobe Backup folder in Files,
          select data.json and every image inside it, and tap Open.
        </p>
        <label className="btn secondary" style={{ width: '100%', display: 'flex' }}>
          {progress ?? 'Choose backup files'}
          <input type="file" multiple hidden disabled={!!progress} accept=".json,image/png,image/*,application/json"
            onChange={(e) => { const f = [...(e.target.files ?? [])]; e.target.value = ''; if (f.length) bringOver(f).catch(() => setProgress(null)) }} />
        </label>

        <p className="muted" style={{ fontSize: 12, lineHeight: 1.5, marginTop: 32 }}>
          Your pieces and looks are saved to your account, so they are safe if you change phones. To add this app to your
          Home Screen, open it in Safari, tap Share, then Add to Home Screen.
        </p>
      </div>
    </PushedPage>
  )
}
