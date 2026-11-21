import { getLang } from '../i18n/lang';

/** The currency word, in the interface language. */
function unit(): string {
  return getLang() === 'ru' ? 'сум' : "so'm";
}

/** Prices are stored and shown in sum (UZS), whole numbers only. */
export function sum(n: number): string {
  // Digit groups and the unit are joined with no-break spaces, so a price never wraps mid-number.
  return Math.round(n).toLocaleString('ru-RU').replace(/\s/g, '\u00a0') + '\u00a0' + unit();
}

const SHORT: Record<string, { b: string; m: string }> = {
  en: { b: 'B', m: 'M' },
  ru: { b: '\u00a0млрд', m: '\u00a0млн' },
  uz: { b: '\u00a0mlrd', m: '\u00a0mln' },
};

export function shortSum(n: number): string {
  const s = SHORT[getLang()];
  if (n >= 1_000_000_000) return `${(n / 1_000_000_000).toFixed(1)}${s.b}\u00a0${unit()}`;
  if (n >= 1_000_000) return `${(n / 1_000_000).toFixed(1)}${s.m}\u00a0${unit()}`;
  return sum(n);
}
