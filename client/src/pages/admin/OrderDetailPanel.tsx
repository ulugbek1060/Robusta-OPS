import { useState } from 'react';
import { X } from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { CHANNEL_LABEL, STATUS_TAG_CLASS } from '../../lib/adminCalc';
import { usd } from '../../lib/format';
import type { Order, OrderStatus } from '../../types/order';

const NEXT_ACTION: Partial<Record<OrderStatus, { label: string; next: OrderStatus }>> = {
  pending: { label: 'Accept order', next: 'new' },
  new: { label: 'Mark ready', next: 'ready' },
  ready: { label: 'Complete', next: 'completed' },
};

/** `2026-09-29T14:05:…` → `2026-09-29 14:05`. */
function stamp(iso: string): string {
  return iso.slice(0, 16).replace('T', ' ');
}

export default function OrderDetailPanel({ order, onClose }: { order: Order; onClose: () => void }) {
  const { setOrderStatus } = useAdmin();
  const { flash } = useUi();
  const [busy, setBusy] = useState(false);

  const act = async (status: OrderStatus) => {
    setBusy(true);
    try {
      await setOrderStatus(order.id, status);
      flash(`#${order.id} → ${status}`);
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
            Ticket
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 19 }}>#{order.id}</div>
        </div>
        <button className="btn btn-ghost btn-icon" onClick={onClose} style={{ marginLeft: 'auto' }} title="Close">
          <X />
        </button>
      </div>
      <div style={{ display: 'flex', gap: 8, alignItems: 'center', marginBottom: 18 }}>
        <span className={`tag ${STATUS_TAG_CLASS[order.status]}`} style={{ textTransform: 'capitalize' }}>
          {order.status}
        </span>
        <span className="tag tag-neutral">{CHANNEL_LABEL[order.channel]}</span>
      </div>

      <div style={{ display: 'flex', gap: 26, marginBottom: 20 }}>
        <div>
          <div className="text-muted" style={{ fontSize: 12 }}>
            Customer
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15 }}>{order.customerName}</div>
          <div className="text-muted" style={{ fontSize: 12 }}>
            {order.customerPhone || 'No phone on file'}
          </div>
        </div>
      </div>

      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15, marginBottom: 10 }}>Items</div>
      <div style={{ display: 'grid', gap: 8, marginBottom: 16 }}>
        {order.lines.map((l) => (
          <div key={l.menuItemId} style={{ display: 'flex', justifyContent: 'space-between', fontSize: 13 }}>
            <span>
              {l.qty > 1 ? `${l.name} × ${l.qty}` : l.name}
            </span>
            <span className="text-muted">{usd(l.price * l.qty)}</span>
          </div>
        ))}
        <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 14, fontFamily: 'var(--font-heading)', paddingTop: 8, borderTop: '1px solid var(--color-divider)' }}>
          <span>Total</span>
          <span>{usd(order.total)}</span>
        </div>
      </div>

      {order.note && (
        <div style={{ fontSize: 13, marginBottom: 16, padding: '10px 12px', borderRadius: 'var(--radius-md)', background: 'var(--color-bg)' }}>
          {order.note}
        </div>
      )}

      <div className="text-muted" style={{ fontSize: 12, marginBottom: 16 }}>
        Placed {stamp(order.placedAt)}
        {order.readyAt && <> · Ready {stamp(order.readyAt)}</>}
        {order.completedAt && <> · Completed {stamp(order.completedAt)}</>}
      </div>

      {(next || canCancel) && (
        <div style={{ display: 'flex', gap: 8 }}>
          {next && (
            <button className="btn btn-primary" onClick={() => act(next.next)} disabled={busy}>
              {next.label}
            </button>
          )}
          {canCancel && (
            <button className="btn btn-ghost" onClick={() => act('cancelled')} disabled={busy}>
              Cancel ticket
            </button>
          )}
        </div>
      )}
    </div>
  );
}
