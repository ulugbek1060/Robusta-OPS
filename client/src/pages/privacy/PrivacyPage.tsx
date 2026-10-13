import { useEffect } from 'react';
import { ArrowLeft } from '@phosphor-icons/react';
import { BrandMark } from '../../components/BrandMark';
import { LanguageSwitcher } from '../../components/LanguageSwitcher';
import { useT } from '../../i18n/I18nContext';
import { intlLocale } from '../../i18n/lang';
import { PRIVACY, PRIVACY_CONTACT, PRIVACY_UPDATED } from './content';

/**
 * The public privacy policy at `/privacy` — the URL the app stores ask for.
 * Readable signed in or out, in whichever language the switcher is set to.
 */
export default function PrivacyPage() {
  const { lang, t } = useT();
  const doc = PRIVACY[lang];
  const updated = new Date(`${PRIVACY_UPDATED}T00:00:00`).toLocaleDateString(intlLocale(lang), {
    year: 'numeric',
    month: 'long',
    day: 'numeric',
  });

  useEffect(() => {
    document.title = `${doc.title} — Robusta`;
  }, [doc.title]);

  return (
    <div className="lp">
      <header className="lp-nav">
        <a href="/" className="lp-brand">
          <BrandMark size={30} />
          <span>Robusta</span>
        </a>
        <LanguageSwitcher style={{ marginLeft: 'auto' }} />
      </header>

      <article className="pp">
        <a href="/" className="btn btn-ghost" style={{ padding: 0, marginBottom: 20 }}>
          <ArrowLeft /> {t('privacy.back')}
        </a>
        <h1>{doc.title}</h1>
        <p className="text-muted" style={{ fontSize: 13 }}>
          {doc.updatedLabel}: {updated}
        </p>
        <p className="pp-intro">{doc.intro}</p>

        {doc.sections.map((s) => (
          <section key={s.heading}>
            <h2>{s.heading}</h2>
            {s.list && (
              <ul>
                {s.list.map((li) => (
                  <li key={li}>{li}</li>
                ))}
              </ul>
            )}
            {s.paragraphs?.map((p) => <p key={p}>{p}</p>)}
          </section>
        ))}

        <section className="pp-contact">
          <p style={{ margin: 0 }}>
            {doc.contactLabel} <a href={`mailto:${PRIVACY_CONTACT.email}`}>{PRIVACY_CONTACT.email}</a>
          </p>
          <p style={{ margin: '4px 0 0' }}>
            {doc.phoneLabel}{' '}
            <a href={`tel:${PRIVACY_CONTACT.phone.replace(/\s/g, '')}`} style={{ whiteSpace: 'nowrap' }}>
              {PRIVACY_CONTACT.phone}
            </a>
          </p>
        </section>
      </article>

      <footer className="lp-footer">
        <span className="text-muted">© {new Date().getFullYear()} Robusta</span>
        <a href="/">{PRIVACY_CONTACT.site}</a>
      </footer>
    </div>
  );
}
