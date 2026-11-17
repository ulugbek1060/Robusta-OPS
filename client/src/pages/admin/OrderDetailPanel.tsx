import { useState } from 'react';
import { X } from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { STATUS_TAG_CLASS } from '../../lib/adminCalc';
import { sum } from '../../lib/format';
import { lineName, type Order, type OrderStatus } from '../../types/order';
import type { MsgKey } from '../../i18n/en';
import { useT } from '../../i18n/I18nContext';
import PickupTag from '../../components/PickupTag';

const NEXT_ACTION: Partial<Record<OrderStatus, { label: MsgKey; next: OrderStatus }>> = {
  pending: { label: 'action.accept', next: 'new' },
  new: { label: 'action.markReady', next: 'ready' },
  ready: { label: 'action.complete', next: 'completed' },
};

/** `2026-09-29T14:05:…` → `2026-09-29 14:05`. */
function stamp(iso: string): string {
  return iso.slice(0, 16).replace('T', ' ');
}

export default function OrderDetailPanel({ order, onClose }: { order: Order; onClose: () => void }) {
  const { setOrderStatus } = useAdmin();
  const { flash } = useUi();
  const { t } = useT();
  const grindLabel = (id: string) => t(`grind.${id}` as MsgKey);
  const [busy, setBusy] = useState(false);

  const act = async (status: OrderStatus) => {
    setBusy(true);
    try {
      await setOrderStatus(order.id, status);
      flash(t('order.flash', { id: order.id, status: t(`status.${status}`) }));
    } finally {
      setBusy(false);
    }
  };

  const canCancel = order.status === 'pending' || order.status === 'new' || order.status === 'ready';
  const next = NEXT_ACTION[order.status];

  return (
    <div
      style={{
        width: 360,
        flex: 'none',
        position: 'sticky',
        top: 24,
        alignSelf: 'flex-start',
        background: 'var(--color-surface)',
        borderRadius: 'var(--radius-md)',
        boxShadow: 'var(--shadow-sm)',
        padding: 20,
        animation: 'adFade .2s ease both',
      }}
    >
      <div style={{ display: 'flex', alignItems: 'flex-start', gap: 10, marginBottom: 4 }}>
        <div>
          <div className="text-muted" style={{ fontSize: 11, letterSpacing: '0.09em', textTransform: 'uppercase' }}>
            {t('order.ticket')}
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 19 }}>#{order.id}</div>
        </div>
        <button className="btn btn-ghost btn-icon" onClick={onClose} style={{ marginLeft: 'auto' }} title={t('common.close')}>
          <X />
        </button>
      </div>
      <div style={{ display: 'flex', gap: 8, alignItems: 'center', marginBottom: 18 }}>
        <span className={`tag ${STATUS_TAG_CLASS[order.status]}`}>
          {t(`status.${order.status}`)}
        </span>
        <span className="tag tag-neutral">{t(`channel.${order.channel}`)}</span>
      </div>

      <div style={{ display: 'flex', gap: 26, marginBottom: 20 }}>
        <div>
          <div className="text-muted" style={{ fontSize: 12 }}>
            {t('col.customer')}
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15 }}>{order.customerName}</div>
          <div className="text-muted" style={{ fontSize: 12 }}>
            {order.customerPhone || t('order.noPhone')}
          </div>
        </div>
        {order.pickupAt && (
          <div>
            <div className="text-muted" style={{ fontSize: 12 }}>
              {t('pickup.label')}
            </div>
            <PickupTag order={order} />
          </div>
        )}
      </div>

      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15, marginBottom: 10 }}>{t('order.items')}</div>
      <div style={{ display: 'grid', gap: 8, marginBottom: 16 }}>
        {order.lines.map((l, i) => (
          <div key={`${l.menuItemId}-${l.size?.id ?? ''}-${i}`} style={{ display: 'flex', justifyContent: 'space-between', fontSize: 13 }}>
            <span>
              {l.qty > 1 ? `${lineName(l, grindLabel)} × ${l.qty}` : lineName(l, grindLabel)}
              {l.kind === 'product' && (
                <span style={{ display: 'block', marginTop: 2 }}>
                  <span className="tag tag-outline">{t('order.fromShelf')}</span>
                  {/* Loud on purpose: a missed grind means a wrong bag handed over. */}
                  {l.grind && l.grind.id !== 'whole' && (
                    <span className="tag tag-accent" style={{ marginLeft: 4, textTransform: 'uppercase', fontWeight: 600 }}>
                      {t('order.grindIt', { grind: grindLabel(l.grind.id) })}
                    </span>
                  )}
                </span>
              )}
            </span>
            <span className="text-muted">{sum(l.price * l.qty)}</span>
          </div>
        ))}
        <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 14, fontFamily: 'var(--font-heading)', paddingTop: 8, borderTop: '1px solid var(--color-divider)' }}>
          <span>{t('common.total')}</span>
          <span>{sum(order.total)}</span>
        </div>
      </div>

      {order.note && (
        <div style={{ fontSize: 13, marginBottom: 16, padding: '10px 12px', borderRadius: 'var(--radius-md)', background: 'var(--color-bg)' }}>
          {order.note}
        </div>
      )}

      <div className="text-muted" style={{ fontSize: 12, marginBottom: 16 }}>
        {t('order.placed', { at: stamp(order.placedAt) })}
        {order.readyAt && <> · {t('order.ready', { at: stamp(order.readyAt) })}</>}
        {order.completedAt && <> · {t('order.completed', { at: stamp(order.completedAt) })}</>}
      </div>

      {(next || canCancel) && (
        <div style={{ display: 'flex', gap: 8 }}>
          {next && (
            <button className="btn btn-primary" onClick={() => act(next.next)} disabled={busy}>
              {t(next.label)}
            </button>
          )}
          {canCancel && (
            <button className="btn btn-ghost" onClick={() => act('cancelled')} disabled={busy}>
              {t('action.cancelTicket')}
            </button>
          )}
        </div>
      )}
    </div>
  );
}
