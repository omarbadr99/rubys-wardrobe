import { useState } from 'react'
import { supabase } from '../data/supabase'
import { Button, Caps } from '../ui/kit'

/**
 * Email and a 6-digit code. A code (not a link) keeps the sign-in inside the
 * Home Screen app: on iPhone, links open in Safari instead.
 */
export function SignIn() {
  const [email, setEmail] = useState('')
  const [code, setCode] = useState('')
  const [sent, setSent] = useState(false)
  const [working, setWorking] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const send = async () => {
    setWorking(true); setError(null)
    const { error } = await supabase!.auth.signInWithOtp({ email: email.trim(), options: { shouldCreateUser: true } })
    setWorking(false)
    if (error) setError(error.message); else setSent(true)
  }

  const verify = async () => {
    setWorking(true); setError(null)
    const { error } = await supabase!.auth.verifyOtp({ email: email.trim(), token: code.trim(), type: 'email' })
    setWorking(false)
    if (error) setError(error.message)
  }

  return (
    <div className="app">
      <div className="screen" style={{ justifyContent: 'center', padding: '0 32px' }}>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 14, alignItems: 'center', textAlign: 'center' }}>
          <h1 className="display" style={{ fontSize: 38, margin: 0 }}>Your closet</h1>
          <p className="muted" style={{ fontSize: 14, margin: '0 0 18px' }}>
            {sent ? `Enter the code we sent to ${email.trim()}.` : 'Sign in with your email. We send you a code, no password.'}
          </p>
        </div>
        {!sent ? (
          <label className="field">
            <Caps className="muted">Email</Caps>
            <input type="email" inputMode="email" autoComplete="email" autoCapitalize="off" value={email}
              placeholder="you@example.com" onChange={(e) => setEmail(e.target.value)}
              onKeyDown={(e) => { if (e.key === 'Enter' && email.includes('@')) send() }} />
          </label>
        ) : (
          <label className="field">
            <Caps className="muted">Code</Caps>
            <input inputMode="numeric" autoComplete="one-time-code" value={code} placeholder="123456"
              style={{ letterSpacing: '0.3em', fontSize: 22 }}
              onChange={(e) => setCode(e.target.value.replace(/\D/g, '').slice(0, 8))}
              onKeyDown={(e) => { if (e.key === 'Enter' && code.length >= 6) verify() }} />
          </label>
        )}
        {error && <p className="coral" style={{ fontSize: 12, marginTop: 12 }}>{error}</p>}
        <div style={{ display: 'flex', flexDirection: 'column', gap: 10, marginTop: 28 }}>
          {!sent ? (
            <Button onClick={send} disabled={working || !email.includes('@')} style={{ flex: '0 0 48px' }}>
              {working ? 'Sending' : 'Send code'}
            </Button>
          ) : (
            <>
              <Button onClick={verify} disabled={working || code.length < 6} style={{ flex: '0 0 48px' }}>
                {working ? 'Checking' : 'Sign in'}
              </Button>
              <Button kind="secondary" onClick={() => { setSent(false); setCode('') }} style={{ flex: '0 0 48px' }}>
                Use another email
              </Button>
            </>
          )}
        </div>
      </div>
    </div>
  )
}
