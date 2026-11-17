import { useState } from 'react';
import { LockKey, Phone, ArrowRight } from '@phosphor-icons/react';
import { ownerApi } from '../lib/ownerApi';
import type { OwnerSession } from '../types/session';
import { errorMessage } from '../lib/http';
import { BrandMark } from '../components/BrandMark';
import { LanguageSwitcher } from '../components/LanguageSwitcher';
import { useT } from '../i18n/I18nContext';

/** The owner app's own sign-in — phone number and password. */
export default function OwnerLogin({ onSignedIn }: { onSignedIn: (s: OwnerSession) => void }) {
  const { t } = useT();
  const [phone, setPhone] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setSubmitting(true);
    setError('');
    try {
      onSignedIn(await ownerApi.login(phone, password));
    } catch (err) {
      setError(errorMessage(err, t('auth.failed')));
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <main style={{ width: 'min(400px, 100%)', margin: '0 auto', padding: '18vh 20px 80px' }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 10, marginBottom: 26 }}>
        <BrandMark size={30} />
        <span style={{ fontFamily: 'var(--font-heading)', fontSize: 19, letterSpacing: '-0.02em' }}>Robusta</span>
        <span className="text-muted" style={{ fontSize: 11, letterSpacing: '0.1em', textTransform: 'uppercase' }}>
          {t('brand.owner')}
        </span>
        <LanguageSwitcher style={{ marginLeft: 'auto' }} />
      </div>

      <h1 style={{ fontSize: 28, margin: '0 0 6px' }}>{t('ownerLogin.title')}</h1>
      <p className="text-muted" style={{ fontSize: 14, marginBottom: 24 }}>
        {t('ownerLogin.subtitle')}
      </p>

      <form
        onSubmit={submit}
        style={{
          display: 'flex',
          flexDirection: 'column',
          gap: 14,
          background: 'var(--color-surface)',
          borderRadius: 'var(--radius-lg)',
          padding: 22,
          boxShadow: 'var(--shadow-sm)',
        }}
      >
        <div className="field">
          <label>{t('ownerLogin.phone')}</label>
          <div style={{ position: 'relative' }}>
            <Phone style={{ position: 'absolute', left: 10, top: '50%', transform: 'translateY(-50%)', fontSize: 15, opacity: 0.5 }} />
            <input
              className="input"
              type="tel"
              autoFocus
              autoComplete="username"
              value={phone}
              onChange={(e) => setPhone(e.target.value)}
              placeholder="+998 90 123 45 67"
              style={{ paddingLeft: 32 }}
            />
          </div>
        </div>

        <div className="field">
          <label>{t('ownerLogin.password')}</label>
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

        {error && <div className="fs-13" style={{ color: 'var(--color-accent-300)' }}>{error}</div>}

        <button className="btn btn-primary btn-block" type="submit" disabled={submitting} style={{ padding: 12, gap: 8 }}>
          {submitting ? t('auth.signingIn') : t('ownerLogin.submit')}
          {!submitting && <ArrowRight />}
        </button>
      </form>

      <div className="fs-13" style={{ marginTop: 18 }}>
        <a href="/" className="btn btn-ghost" style={{ padding: 0 }}>
          {t('ownerLogin.staffLink')}
        </a>
      </div>
    </main>
  );
}
