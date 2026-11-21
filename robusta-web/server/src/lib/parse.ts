/** Narrows an untrusted value to one of a fixed list, e.g. a status from the query string. */
export function oneOf<T extends string>(list: readonly T[], v: unknown): v is T {
  return typeof v === 'string' && (list as readonly string[]).includes(v);
}

/** A body field as trimmed text; anything that is not a string reads as empty. */
export function trimmedText(v: unknown): string {
  return typeof v === 'string' ? v.trim() : '';
}

/** A `YYYY-MM-DD` query value as a date, or null when absent or unreadable. */
export function queryDate(v: unknown): Date | null {
  if (typeof v !== 'string' || !v) return null;
  const d = new Date(v);
  return Number.isNaN(d.getTime()) ? null : d;
}
