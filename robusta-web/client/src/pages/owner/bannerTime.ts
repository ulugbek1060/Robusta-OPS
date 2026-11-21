/**
 * Banner dates are entered and shown in Tashkent time (UTC+5, no daylight
 * saving) whatever the owner's computer is set to, and stored as UTC.
 */
const OFFSET_MS = 5 * 60 * 60 * 1000;

/** ISO → `YYYY-MM-DDTHH:mm` for a `datetime-local` input, in Tashkent time. */
export function toTashkentInput(iso: string | null): string {
  if (!iso) return '';
  return new Date(new Date(iso).getTime() + OFFSET_MS).toISOString().slice(0, 16);
}

/** A `datetime-local` value read as Tashkent time → ISO, or null when empty. */
export function fromTashkentInput(value: string): string | null {
  if (!value) return null;
  const d = new Date(`${value}:00+05:00`);
  return Number.isNaN(d.getTime()) ? null : d.toISOString();
}

/** Short Tashkent date for the list: "1 Dec 2026, 09:00". */
export function formatTashkent(iso: string, locale: string): string {
  return new Date(iso).toLocaleString(locale, {
    timeZone: 'Asia/Tashkent',
    day: 'numeric',
    month: 'short',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  });
}
