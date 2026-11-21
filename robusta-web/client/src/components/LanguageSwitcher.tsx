import { useT } from '../i18n/I18nContext';
import { LANG_NAMES, LANGS } from '../i18n/lang';

/** UZ · RU · EN — compact enough for the sidebar, which becomes a top bar on a phone. */
export function LanguageSwitcher({ style }: { style?: React.CSSProperties }) {
  const { lang, setLang, t } = useT();
  return (
    <div className="lang-switch" role="group" aria-label={t('common.language')} style={style}>
      {LANGS.map((l) => (
        <button
          key={l}
          type="button"
          className={l === lang ? 'is-active' : undefined}
          aria-pressed={l === lang}
          title={LANG_NAMES[l]}
          lang={l}
          onClick={() => setLang(l)}
        >
          {l.toUpperCase()}
        </button>
      ))}
    </div>
  );
}
