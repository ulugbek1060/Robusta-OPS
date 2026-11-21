import { lineName, type Order, type OrderStatus } from '../types/order';

/** Calendar days between the date and today, in local time. */
export function daysAgo(dateIso: string): number {
  const ms = new Date().setHours(0, 0, 0, 0) - new Date(dateIso).setHours(0, 0, 0, 0);
  return Math.round(ms / 86_400_000);
}

/** [grindLabel] shows a shelf product's grind in the interface language. */
export function orderItemsSummary(o: Order, grindLabel?: (id: string) => string): string {
  return o.lines.map((l) => (l.qty > 1 ? `${lineName(l, grindLabel)} × ${l.qty}` : lineName(l, grindLabel))).join(', ');
}

export function isToday(iso: string): boolean {
  return daysAgo(iso) === 0;
}

export function minutesSince(iso: string): number {
  return Math.max(0, Math.round((Date.now() - new Date(iso).getTime()) / 60_000));
}

export const STATUS_TAG_CLASS: Record<OrderStatus, string> = {
  pending: 'tag-danger',
  new: 'tag-outline',
  ready: 'tag-accent',
  completed: 'tag-neutral',
  cancelled: 'tag-danger',
};
