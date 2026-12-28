/**
 * Phone numbers are the staff login identifier, so the stored form has to be
 * canonical — a worker typing `+998 90 123 45 67` must match the same number
 * saved as `998901234567`. Digits only, with a leading `00` trunk prefix
 * dropped so the international and local spellings collapse together.
 */
export function normalizePhone(raw: unknown): string {
  if (typeof raw !== 'string') return '';
  const digits = raw.replace(/\D+/g, '');
  return digits.startsWith('00') ? digits.slice(2) : digits;
}

/** Short enough to be a typo, long enough to be a real number. */
export function isValidPhone(normalized: string): boolean {
  return normalized.length >= 7 && normalized.length <= 15;
}

/**
 * The same Uzbek number with and without its country code. The apps and the
 * website now always send 998…, but older records may hold the 9 digits alone.
 */
export function phoneForms(normalized: string): string[] {
  if (normalized.length === 12 && normalized.startsWith('998')) return [normalized, normalized.slice(3)];
  if (normalized.length === 9) return [normalized, `998${normalized}`];
  return [normalized];
}

/** Matches these digits in a stored number, whatever punctuation is between them. */
export function digitsPattern(digits: string): string {
  return digits.split('').join('[^0-9]*');
}

/** Matches every way the same number may have been typed into a customer record. */
export function samePhone(normalized: string): RegExp {
  return new RegExp(`^[^0-9]*(?:${phoneForms(normalized).map(digitsPattern).join('|')})[^0-9]*$`);
}
