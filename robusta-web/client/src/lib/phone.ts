/**
 * Uzbek phone numbers, shown and typed as `+998 90 123 45 67`. Numbers from
 * other countries, already saved or pasted with their `+`, are kept as they are.
 * Same rules in both apps: lib/core/phone_format.dart.
 */
const COUNTRY = '+998';
const PREFIX = `${COUNTRY} `;

const digitsOf = (s: string) => s.replace(/\D/g, '');

/** The 9 local digits when `raw` is a whole Uzbek number, however written. */
function wholeLocal(raw: string): string | null {
  let d = digitsOf(raw);
  if (d.length === 14 && d.startsWith('00')) d = d.slice(2);
  if (d.length === 12 && d.startsWith('998')) return d.slice(3);
  if (d.length === 9 && !raw.trimStart().startsWith('+')) return d;
  return null;
}

function group(local: string): string {
  return PREFIX + [local.slice(0, 2), local.slice(2, 5), local.slice(5, 7), local.slice(7)].filter(Boolean).join(' ');
}

/** A saved number for reading: `998901234567` → `+998 90 123 45 67`. */
export function formatPhone(raw: string): string {
  const local = wholeLocal(raw);
  if (local !== null) return group(local);
  // The server keeps digits only; a foreign number gets its + back.
  return /^\d{10,15}$/.test(raw) ? `+${raw}` : raw;
}

/** What a phone field shows for a saved number: `+998 ` when there is none. */
export function phoneFieldText(raw: string): string {
  return phoneValue(raw) === '' ? PREFIX : formatPhone(raw);
}

/** What was typed, or '' while the field holds nothing but the country code. */
export function phoneValue(text: string): string {
  const t = text.trim();
  return t === COUNTRY || digitsOf(t) === '' ? '' : t;
}

/** All 9 digits after +998, or a plausible number from another country. */
export function isPhoneComplete(text: string): boolean {
  const n = digitsOf(text).length;
  return text.trimStart().startsWith(COUNTRY) ? n === 12 : n >= 7 && n <= 15;
}

/** Whether a search term is part of this number, whatever spaces either has. */
export function phoneIncludes(phone: string, term: string): boolean {
  return /^[\d\s()+-]+$/.test(term) && digitsOf(term) !== '' && digitsOf(phone).includes(digitsOf(term));
}

interface Edit {
  text: string;
  caret: number;
}

/** The caret goes right after the `before`th local digit. */
function uzbek(digits: string, before: number): Edit {
  const local = digits.slice(0, 9);
  return { text: group(local), caret: group(local.slice(0, Math.max(0, before))).length };
}

/** Keeps `+998 ` in place and groups the digits as they are typed or pasted. */
export function editPhone(was: string, raw: string, caret: number): Edit {
  const refused = { text: was, caret: Math.min(caret, was.length) };

  // What this edit put in, between the parts it left alone.
  let p = 0;
  while (p < was.length && p < raw.length && was[p] === raw[p]) p++;
  let s = 0;
  while (s < was.length - p && s < raw.length - p && was[was.length - 1 - s] === raw[raw.length - 1 - s]) s++;
  const put = raw.slice(p, raw.length - s);

  // A whole number pasted or autofilled replaces whatever was there.
  const whole = wholeLocal(put);
  if (whole !== null) return uzbek(whole, 9);

  const foreign = { text: raw.replace(/[^\d+\s()-]/g, ''), caret };
  if (raw.startsWith(COUNTRY)) {
    const local = digitsOf(raw.slice(COUNTRY.length));
    if (local.length > 9 && digitsOf(was).length >= 12) return { text: was, caret: Math.max(PREFIX.length, p) };
    return uzbek(local, digitsOf(raw.slice(0, caret)).length - 3);
  }
  if (was.startsWith(COUNTRY)) {
    if (raw.startsWith('+') && digitsOf(put).length >= 2) return foreign;
    // The edit ran into the country code: put the code back.
    const kept = digitsOf(was.slice(Math.max(PREFIX.length, was.length - s)));
    const typed = digitsOf(put);
    if (typed.length + kept.length > 9) return refused;
    return uzbek(typed + kept, typed.length);
  }
  if (!raw.startsWith('+') && digitsOf(raw).length <= 9) return uzbek(digitsOf(raw), digitsOf(raw.slice(0, caret)).length);
  return digitsOf(raw).length > 15 ? refused : foreign;
}
