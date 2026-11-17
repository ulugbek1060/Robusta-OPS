import { Clock, Lightning } from '@phosphor-icons/react';
import type { Order } from '../types/order';
import { useT } from '../i18n/I18nContext';

/** "HH:mm" in the browser's time zone. */
export function hhmm(iso: string): string {
  const d = new Date(iso);
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
}

/** When the ticket is due: its pickup time, or when it was placed. */
export function dueAt(o: Pick<Order, 'pickupAt' | 'placedAt'>): string {
  return o.pickupAt ?? o.placedAt;
}

/**
 * When the customer collects an app ticket (docs/pickup-time.md): "⚡ Now ·
 * ready by 10:44", or "⏰ Pickup 11:20 · 35 min left" — red within 10 minutes
 * of a chosen time and once it has passed. Nothing on counter tickets.
 */
export default function PickupTag({ order }: { order: Order }) {
  const { t } = useT();
  if (!order.pickupAt) return null;
  const time = hhmm(order.pickupAt);
  const scheduled = order.pickupMode === 'scheduled';
  const left = Math.floor((new Date(order.pickupAt).getTime() - Date.now()) / 60000);

  // Amber for "now", red when a chosen time is close or past, else the accent.
  const color = !scheduled ? '#b7791f' : left <= 10 ? '#c0392b' : 'var(--color-accent)';
  const text = !scheduled
    ? t('pickup.now', { time })
    : `${t('pickup.at', { time })} · ${left < 0 ? t('pickup.late', { n: -left }) : t('pickup.left', { n: left })}`;

  return (
    <div style={{ display: 'inline-flex', alignItems: 'center', gap: 5, fontSize: 12, fontWeight: 600, color }}>
      {scheduled ? <Clock weight="fill" /> : <Lightning weight="fill" />}
      {text}
    </div>
  );
}
