import { useEffect, type ReactNode } from 'react';
import { ArrowLeft, EnvelopeSimple, Globe, Phone } from '@phosphor-icons/react';
import { BrandMark } from '../../components/BrandMark';
import { LanguageSwitcher } from '../../components/LanguageSwitcher';
import { useT } from '../../i18n/I18nContext';
import { intlLocale, isLang, type Lang } from '../../i18n/lang';
import { CONTACT, LEGAL_PATHS, type LegalText } from './legalDoc';

/**
 * The page shell for a public legal document (privacy policy, terms of use):
 * readable signed in or out, in whichever language the switcher is set to.
 * The mobile app adds `?lang=uz|ru|en` so the page opens in the app's language.
 */
/** `children` go right after the intro: the deletion page's form. */
export default function LegalPage({ text, children }: { text: LegalText; children?: ReactNode }) {
  const { lang, setLang, t } = useT();

  useEffect(() => {
    const asked = new URLSearchParams(window.location.search).get('lang');
    if (isLang(asked)) setLang(asked);
  }, [setLang]);

  const doc = text.docs[lang];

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
        <p className="text-muted fs-13">
          {doc.updatedLabel}: {formatDate(text.updated, lang)}
        </p>
        <p className="pp-intro">{doc.intro}</p>
        {children}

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

        <section className="pp-contact" id="contact">
          <h2>{doc.contactHeading}</h2>
          <p>{doc.contactLabel}</p>
          <ul className="pp-contact-list">
            <li>
              <a href={`mailto:${CONTACT.email}`}>
                <EnvelopeSimple size={20} aria-hidden />
                <span>
                  <small>{doc.emailLabel}</small>
                  {CONTACT.email}
                </span>
              </a>
            </li>
            <li>
              <a href={`tel:${CONTACT.phone.replace(/\s/g, '')}`}>
                <Phone size={20} aria-hidden />
                <span>
                  <small>{doc.phoneLabel}</small>
                  {CONTACT.phone}
                </span>
              </a>
            </li>
            <li>
              <a href={`https://${CONTACT.site}`}>
                <Globe size={20} aria-hidden />
                <span>
                  <small>{doc.siteLabel}</small>
                  {CONTACT.site}
                </span>
              </a>
            </li>
          </ul>
        </section>
      </article>

      <footer className="lp-footer">
        <span className="text-muted">© {new Date().getFullYear()} Robusta</span>
        <a href={LEGAL_PATHS.privacy}>{t('privacy.link')}</a>
        <a href={LEGAL_PATHS.terms}>{t('terms.link')}</a>
        <a href={LEGAL_PATHS.deletion}>{t('deletion.link')}</a>
      </footer>
    </div>
  );
}

// Browsers ship no Uzbek month names (they print "2026 M11 17"), so Uzbek is spelled out here.
const UZ_MONTHS = ['yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun', 'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr'];

function formatDate(iso: string, lang: Lang): string {
  const d = new Date(`${iso}T00:00:00`);
  if (lang === 'uz') return `${d.getFullYear()}-yil ${d.getDate()}-${UZ_MONTHS[d.getMonth()]}`;
  return d.toLocaleDateString(intlLocale(lang), { year: 'numeric', month: 'long', day: 'numeric' });
}
