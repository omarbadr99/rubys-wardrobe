import { useEffect, useMemo, useState } from 'react'
import type { Session } from '@supabase/supabase-js'
import { supabase, supabaseConfigured, SupabaseRepo } from './data/supabase'
import { DemoRepo } from './data/demo'
import { StoreProvider } from './store'
import { SignIn } from './screens/SignIn'
import { Main } from './screens/Main'

const demo = import.meta.env.VITE_DEMO === '1' || !supabaseConfigured

/** Signs in (unless in demo mode), then opens her wardrobe. */
export function App() {
  const [session, setSession] = useState<Session | null | undefined>(demo ? null : undefined)

  useEffect(() => {
    if (demo || !supabase) return
    supabase.auth.getSession().then(({ data }) => setSession(data.session))
    const { data } = supabase.auth.onAuthStateChange((_e, s) => setSession(s))
    return () => data.subscription.unsubscribe()
  }, [])

  const userId = session?.user.id
  const repo = useMemo(() => {
    if (demo) return new DemoRepo()
    if (supabase && userId) return new SupabaseRepo(supabase, userId)
    return null
  }, [userId])

  if (session === undefined) return <div className="app" />
  if (!repo) return <SignIn />
  return (
    <StoreProvider key={userId ?? 'demo'} repo={repo}>
      <Main />
    </StoreProvider>
  )
}
