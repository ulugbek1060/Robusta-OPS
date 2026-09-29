import { useState } from 'react';
import { Storefront, Phone, LockKey, ArrowRight } from '@phosphor-icons/react';
import { staffApi } from '../lib/staffApi';
import type { StaffSession } from '../types/session';
import { errorMessage } from '../lib/http';

/**
 * The way into the staff app. A worker enters the phone number and password
 * the owner issued them and lands in their own filial — the branch comes from
 * their record on the server, so there is nothing here to choose.
 *
 * The owner panel is a separate app at /owner, with its own sign-in.
 */
export default function LandingPage({ onSignedIn }: { onSignedIn: (s: StaffSession) => void }) {
  const [phone, setPhone] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setSubmitting(true);
    setError('');
    try {
      onSignedIn(await staffApi.login(phone, password));
    } catch (err) {
      setError(errorMessage(err, 'Sign-in failed'));
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <main className="lp-shell">
      <section className="lp-hero">
        <div style={{ display: 'flex', alignItems: 'center', gap: 10, marginBottom: 28 }}>
          <div
            style={{
              width: 34,
              height: 34,
              borderRadius: 9,
              background: 'var(--color-accent)',
              display: 'grid',
              placeItems: 'center',
              color: '#fff',
              fontFamily: 'var(--font-heading)',
              fontSize: 16,
            }}
          >
            R
          </div>
          <span style={{ fontFamily: 'var(--font-heading)', fontSize: 22, letterSpacing: '-0.02em' }}>Robusta</span>
        </div>

        <h1 style={{ fontSize: 'clamp(34px, 5vw, 52px)', margin: '0 0 14px', maxWidth: '13ch' }}>Every filial, run its own way.</h1>
        <p className="text-muted" style={{ fontSize: 16, maxWidth: '46ch', margin: '0 0 32px' }}>
          One account per member of staff. Sign in and the counter, the queue, the menu and the loyalty book for your branch — and only
          your branch — open up.
        </p>

        <ul style={{ listStyle: 'none', padding: 0, margin: 0, display: 'flex', flexDirection: 'column', gap: 12 }}>
          {['Your own live ticket queue', 'Prices and menu set per branch', 'Loyalty balances that stay with your filial'].map((line) => (
            <li key={line} style={{ display: 'flex', alignItems: 'center', gap: 10, fontSize: 14 }}>
              <Storefront weight="fill" style={{ color: 'var(--color-accent)', fontSize: 16, flexShrink: 0 }} />
              {line}
            </li>
          ))}
        </ul>
      </section>

      <section className="lp-panel">
        <div className="lp-card">
          <div className="text-muted" style={{ fontSize: 12, letterSpacing: '0.09em', textTransform: 'uppercase', marginBottom: 8 }}>
            Robusta · Staff
          </div>
          <h2 style={{ fontSize: 26, margin: '0 0 6px' }}>Kirish</h2>
          <p className="text-muted" style={{ fontSize: 14, margin: '0 0 22px' }}>
            Enter your phone number and password to open your branch.
          </p>

          <form onSubmit={submit} style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
            <div className="field">
              <label>Phone number</label>
              <div style={{ position: 'relative' }}>
                <Phone style={{ position: 'absolute', left: 10, top: '50%', transform: 'translateY(-50%)', fontSize: 15, opacity: 0.5 }} />
                <input
                  className="input"
                  type="tel"
                  autoFocus
                  autoComplete="username"
                  value={phone}
                  onChange={(e) => setPhone(e.target.value)}
                  placeholder="+998 90 111 22 01"
                  style={{ paddingLeft: 32 }}
                />
              </div>
            </div>

            <div className="field">
              <label>Password</label>
              <div style={{ position: 'relative' }}>
                <LockKey style={{ position: 'absolute', left: 10, top: '50%', transform: 'translateY(-50%)', fontSize: 15, opacity: 0.5 }} />
                <input
                  className="input"
                  type="password"
                  autoComplete="current-password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="••••••••"
                  style={{ paddingLeft: 32 }}
                />
              </div>
            </div>

            {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}

            <button className="btn btn-primary btn-block" type="submit" disabled={submitting} style={{ padding: 12, gap: 8 }}>
              {submitting ? 'Signing in…' : 'Kirish'}
              {!submitting && <ArrowRight />}
            </button>
          </form>

          <div style={{ marginTop: 20, paddingTop: 16, borderTop: '1px solid var(--color-divider)', fontSize: 13 }}>
            <a href="/owner" className="btn btn-ghost" style={{ padding: 0 }}>
              Owner? Open the owner panel
            </a>
          </div>
        </div>
      </section>
    </main>
  );
}
