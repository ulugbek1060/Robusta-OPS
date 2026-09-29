export const HOUR_MS = 60 * 60 * 1000;
export const DAY_MS = 24 * HOUR_MS;

/** The moment `days` whole days before now. */
export function daysBeforeNow(days: number): Date {
  return new Date(Date.now() - days * DAY_MS);
}
