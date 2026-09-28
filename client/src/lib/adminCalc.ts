import type { Order, OrderStatus } from '../types/order';

export function daysAgo(dateIso: string): number {
  const placed = new Date(dateIso);
  const now = new Date();
  const ms = now.setHours(0, 0, 0, 0) - new Date(placed).setHours(0, 0, 0, 0);
  return Math.round(ms / 86_400_000);
}

export function inRange(o: Order, range: number): boolean {
  return daysAgo(o.placedAt) < range;
}

export function orderItemsSummary(o: Order): string {
  return o.lines.map((l) => (l.qty > 1 ? `${l.name} × ${l.qty}` : l.name)).join(', ');
}

export function pctDelta(a: number, b: number): number {
  return b ? Math.round(((a - b) / b) * 100) : 0;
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

export const CHANNEL_LABEL: Record<Order['channel'], string> = {
  app: 'App',
  kiosk: 'Kiosk',
  counter: 'Counter',
};
