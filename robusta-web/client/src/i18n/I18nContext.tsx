import { createContext, useCallback, useContext, useMemo, useState, type ReactNode } from 'react';
import { en, type Messages, type Msg, type MsgKey } from './en';
import { ru } from './ru';
import { uz } from './uz';
import { getLang, intlLocale, storeLang, type Lang } from './lang';

const DICTS: Record<Lang, Messages> = { en, ru, uz };

type Vars = Record<string, string | number>;
export type Translate = (key: MsgKey, vars?: Vars) => string;

interface I18nValue {
  lang: Lang;
  setLang: (lang: Lang) => void;
  t: Translate;
}

const I18nContext = createContext<I18nValue | null>(null);

function pick(msg: Msg, lang: Lang, n: unknown): string {
  if (typeof msg === 'string') return msg;
  const form = typeof n === 'number' ? new Intl.PluralRules(intlLocale(lang)).select(n) : 'other';
  return msg[form as keyof typeof msg] ?? msg.other;
}

export function I18nProvider({ children }: { children: ReactNode }) {
  const [lang, setLangState] = useState<Lang>(getLang);

  const setLang = useCallback((next: Lang) => {
    storeLang(next);
    setLangState(next);
  }, []);

  const t = useCallback<Translate>(
    (key, vars) => {
      const text = pick(DICTS[lang][key] ?? en[key], lang, vars?.n);
      return vars ? text.replace(/\{(\w+)\}/g, (slot, name: string) => (name in vars ? String(vars[name]) : slot)) : text;
    },
    [lang]
  );

  const value = useMemo(() => ({ lang, setLang, t }), [lang, setLang, t]);
  return <I18nContext.Provider value={value}>{children}</I18nContext.Provider>;
}

export function useT(): I18nValue {
  const ctx = useContext(I18nContext);
  if (!ctx) throw new Error('useT must be used within I18nProvider');
  return ctx;
}
