import { useState } from 'react';
import { CheckCircle, Storefront, Phone, LockKey, ArrowRight, Coffee, Timer, Gift, MapPin, AppleLogo, GooglePlayLogo } from '@phosphor-icons/react';
import { staffApi } from '../lib/staffApi';
import type { StaffSession } from '../types/session';
import { errorMessage } from '../lib/http';
import { BrandMark } from '../components/BrandMark';
import { LanguageSwitcher } from '../components/LanguageSwitcher';
import { PhoneMockup } from '../components/PhoneMockup';
import { useT } from '../i18n/I18nContext';
import { LEGAL_PATHS } from './legal/legalDoc';

/**
 * The public front page at `/`: what the Robusta app does, shown on three app
 * screenshots (home, menu, profile), and — further down — the way into the staff app. A worker enters the
 * phone number and password the owner issued them and lands in their own
 * filial; the branch comes from their record on the server, so there is
 * nothing here to choose.
 *
 * The owner panel is a separate app at /owner, with its own sign-in.
 */
export default function LandingPage({ onSignedIn }: { onSignedIn: (s: StaffSession) => void }) {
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
      onSignedIn(await staffApi.login(phone, password));
    } catch (err) {
      setError(errorMessage(err, t('auth.failed')));
    } finally {
      setSubmitting(false);
    }
  };

  const features = [
    { icon: Coffee, title: t('landing.f1Title'), text: t('landing.f1Text') },
    { icon: Timer, title: t('landing.f2Title'), text: t('landing.f2Text') },
    { icon: Gift, title: t('landing.f3Title'), text: t('landing.f3Text') },
    { icon: MapPin, title: t('landing.f4Title'), text: t('landing.f4Text') },
  ];

  const screens = [
    { src: '/screens/app-home.jpg', alt: t('landing.shotHome'), icon: Storefront, kicker: t('landing.s1Kicker'), title: t('landing.s1Title'), text: t('landing.s1Text') },
    { src: '/screens/app-menu.jpg', alt: t('landing.shotMenu'), icon: Coffee, kicker: t('landing.s2Kicker'), title: t('landing.s2Title'), text: t('landing.s2Text') },
    { src: '/screens/app-profile.jpg', alt: t('landing.shotProfile'), icon: Gift, kicker: t('landing.s3Kicker'), title: t('landing.s3Title'), text: t('landing.s3Text') },
  ];

  return (
    <div className="lp">
      <header className="lp-nav">
        <a href="/" className="lp-brand">
          <BrandMark size={30} />
          <span>Robusta</span>
        </a>
        <LanguageSwitcher style={{ marginLeft: 'auto' }} />
        <a href="#sign-in" className="btn btn-primary lp-nav-cta">
          {t('landing.navSignIn')}
        </a>
      </header>

      <section className="lp-hero">
        <div className="lp-hero-copy">
          <div className="lp-kicker">{t('landing.appKicker')}</div>
          <h1>{t('landing.appTitle')}</h1>
          <p className="text-muted lp-lead">{t('landing.appLead')}</p>
          <div className="lp-stores">
            <span className="lp-store"><AppleLogo weight="fill" />App Store</span>
            <span className="lp-store"><GooglePlayLogo weight="fill" />Google Play</span>
            <span className="text-muted fs-13">
              {t('landing.storesSoon')}
            </span>
          </div>
        </div>
        <div className="lp-phones">
          <PhoneMockup src="/screens/app-menu.jpg" alt={t('landing.shotMenu')} className="phone-left" />
          <PhoneMockup src="/screens/app-profile.jpg" alt={t('landing.shotProfile')} className="phone-right" />
          <PhoneMockup src="/screens/app-home.jpg" alt={t('landing.shotHome')} className="phone-center" />
        </div>
      </section>

      <section className="lp-show">
        <div className="lp-show-head">
          <h2>{t('landing.showTitle')}</h2>
          <p className="text-muted">{t('landing.showLead')}</p>
        </div>
        {screens.map(({ src, alt, kicker, title, text, icon: Icon }, i) => (
          <div key={src} className={`lp-show-row${i % 2 ? ' is-flipped' : ''}`}>
            <div className="lp-show-shot">
              <PhoneMockup src={src} alt={alt} />
            </div>
            <div className="lp-show-copy">
              <span className="lp-show-step">
                <Icon weight="fill" />
                {String(i + 1).padStart(2, '0')} · {kicker}
              </span>
              <h3>{title}</h3>
              <p className="text-muted">{text}</p>
            </div>
          </div>
        ))}
      </section>

      <section className="lp-features">
        {features.map(({ icon: Icon, title, text }) => (
          <div key={title} className="lp-feature">
            <span className="lp-feature-icon">
              <Icon weight="fill" />
            </span>
            <h3>{title}</h3>
            <p className="text-muted">{text}</p>
          </div>
        ))}
      </section>

      <section className="lp-staff" id="sign-in">
        <div className="lp-staff-copy">
          <div className="lp-kicker">{t('landing.kicker')}</div>
          <h2>{t('landing.title')}</h2>
          <p className="text-muted lp-lead">
            {t('landing.lead')}
          </p>
          <ul className="lp-points">
            {[t('landing.point1'), t('landing.point2'), t('landing.point3')].map((line) => (
              <li key={line}>
                <CheckCircle weight="fill" />
                {line}
              </li>
            ))}
          </ul>
        </div>

        <div className="lp-card">
          <h3 className="lp-card-title">{t('landing.heading')}</h3>
          <p className="text-muted lp-card-lead">
            {t('landing.subtitle')}
          </p>

          <form onSubmit={submit} className="auth-form">
            <div className="field">
              <label>{t('auth.phone')}</label>
              <div className="input-icon">
                <Phone aria-hidden />
                <input
                  className="input"
                  type="tel"
                  autoComplete="username"
                  value={phone}
                  onChange={(e) => setPhone(e.target.value)}
                  placeholder="+998 90 111 22 01"
                />
              </div>
            </div>

            <div className="field">
              <label>{t('auth.password')}</label>
              <div className="input-icon">
                <LockKey aria-hidden />
                <input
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
              {submitting ? t('auth.signingIn') : t('auth.signIn')}
              {!submitting && <ArrowRight weight="bold" />}
            </button>
          </form>

          <a href="/owner" className="auth-switch">
            {t('landing.ownerLink')}
          </a>
        </div>
      </section>

      <footer className="lp-footer">
        <span className="text-muted">© {new Date().getFullYear()} Robusta</span>
        <a href={LEGAL_PATHS.privacy}>{t('privacy.link')}</a>
        <a href={LEGAL_PATHS.terms}>{t('terms.link')}</a>
        <a href="/owner">{t('landing.footerOwner')}</a>
      </footer>
    </div>
  );
}
