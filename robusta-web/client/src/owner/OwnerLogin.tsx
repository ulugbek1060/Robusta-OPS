import { useState } from 'react';
import { LockKey, Phone, ArrowRight, ChartPieSlice } from '@phosphor-icons/react';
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
    <main className="auth">
      <section className="auth-aside" aria-hidden>
        <div className="auth-aside-brand">
          <BrandMark size={34} />
          <span>Robusta</span>
        </div>
        <div className="auth-aside-copy">
          <ChartPieSlice weight="fill" className="auth-aside-icon" />
          <p>{t('ownerLogin.subtitle')}</p>
        </div>
      </section>

      <section className="auth-panel">
        <div className="auth-top">
          <a href="/" className="auth-brand">
            <BrandMark size={28} />
            <span>Robusta</span>
            <small>{t('brand.owner')}</small>
          </a>
          <LanguageSwitcher />
        </div>

        <div className="auth-body">
          <h1>{t('ownerLogin.title')}</h1>
          <p className="text-muted auth-lead">{t('ownerLogin.subtitle')}</p>

          <form onSubmit={submit} className="auth-form">
            <div className="field">
              <label htmlFor="owner-phone">{t('ownerLogin.phone')}</label>
              <div className="input-icon">
                <Phone aria-hidden />
                <input
                  id="owner-phone"
                  className="input"
                  type="tel"
                  autoFocus
                  autoComplete="username"
                  value={phone}
                  onChange={(e) => setPhone(e.target.value)}
                  placeholder="+998 90 123 45 67"
                />
              </div>
            </div>

            <div className="field">
              <label htmlFor="owner-password">{t('ownerLogin.password')}</label>
              <div className="input-icon">
                <LockKey aria-hidden />
                <input
                  id="owner-password"
                  className="input"
                  type="password"
                  autoComplete="current-password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="••••••••"
                />
              </div>
            </div>

            {error && <div className="form-error" role="alert">{error}</div>}

            <button className="btn btn-primary btn-lg btn-block" type="submit" disabled={submitting}>
              {submitting ? t('auth.signingIn') : t('ownerLogin.submit')}
              {!submitting && <ArrowRight weight="bold" />}
            </button>
          </form>

          <a href="/" className="auth-switch">
            {t('ownerLogin.staffLink')}
          </a>
        </div>
      </section>
    </main>
  );
}
