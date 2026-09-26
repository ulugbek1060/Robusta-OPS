import { useState, useSyncExternalStore } from 'react';
import { CheckCircle, SpeakerHigh, SpeakerSlash, X } from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { CHANNEL_LABEL, isToday, minutesSince, orderItemsSummary } from '../../lib/adminCalc';
import { usd } from '../../lib/format';
import { enableSound, getSoundState, muteSound, subscribeSound } from '../../lib/chime';
import type { Order } from '../../types/order';

function TicketCard({ order, action }: { order: Order; action: { label: string; onClick: () => void } }) {
  const { flash } = useUi();
  const { setOrderStatus } = useAdmin();
  const [busy, setBusy] = useState(false);

  const cancel = async () => {
    setBusy(true);
    try {
      await setOrderStatus(order.id, 'cancelled');
      flash(`#${order.id} cancelled`);
    } finally {
      setBusy(false);
    }
  };

  const minutes = minutesSince(order.status === 'ready' && order.readyAt ? order.readyAt : order.placedAt);

  return (
    <div style={{ background: 'var(--color-bg)', borderRadius: 'var(--radius-md)', padding: 14, animation: 'adFade .2s ease both' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 4 }}>
        <span style={{ fontFamily: 'var(--font-heading)', fontSize: 14 }}>#{order.id}</span>
        <span className="tag tag-neutral">{CHANNEL_LABEL[order.channel]}</span>
      </div>
      <div style={{ fontSize: 14, marginBottom: 2 }}>{order.customerName}</div>
      <div className="text-muted" style={{ fontSize: 12, marginBottom: 8 }}>
        {orderItemsSummary(order)}
      </div>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 10 }}>
        <span className="text-muted" style={{ fontSize: 12 }}>
          {minutes} min ago
        </span>
        <span style={{ fontFamily: 'var(--font-heading)', fontSize: 14 }}>{usd(order.total)}</span>
      </div>
      <div style={{ display: 'flex', gap: 8 }}>
        <button className="btn btn-primary btn-block" onClick={action.onClick} disabled={busy}>
          {action.label}
        </button>
        <button className="btn btn-ghost btn-icon" onClick={cancel} disabled={busy} title="Cancel ticket">
          <X />
        </button>
      </div>
    </div>
  );
}

/**
 * Whether new tickets chime. Browsers block audio until the page is tapped, so
 * after a reload this reads "Enable sound" until someone presses it (or touches
 * the board anywhere); once on, pressing it again mutes.
 */
function SoundToggle() {
  const state = useSyncExternalStore(subscribeSound, getSoundState);
  if (state === 'on') {
    return (
      <button className="btn btn-ghost" onClick={muteSound} title="Mute the new-ticket chime">
        <SpeakerHigh /> Sound on
      </button>
    );
  }
  return (
    <button className={state === 'locked' ? 'btn btn-primary' : 'btn btn-secondary'} onClick={() => void enableSound()} title="Chime when a new ticket arrives">
      <SpeakerSlash /> Enable sound
    </button>
  );
}

export default function AdminLiveOrders({ onCounterOrder }: { onCounterOrder: () => void }) {
  const { orders, setOrderStatus, q } = useAdmin();
  const { flash } = useUi();

  const query = q.toLowerCase().trim();
  const matches = (o: Order) => !query || `${o.id} ${o.customerName} ${o.customerPhone}`.toLowerCase().includes(query);

  const newTickets = orders.filter((o) => o.status === 'new' && matches(o)).sort((a, b) => (a.placedAt < b.placedAt ? -1 : 1));
  const readyTickets = orders.filter((o) => o.status === 'ready' && matches(o)).sort((a, b) => (a.placedAt < b.placedAt ? -1 : 1));

  const avgWait = newTickets.length ? Math.round(newTickets.reduce((a, o) => a + minutesSince(o.placedAt), 0) / newTickets.length) : 0;
  const oldestReady = readyTickets.length ? Math.max(...readyTickets.map((o) => minutesSince(o.readyAt || o.placedAt))) : 0;
  const ordersToday = orders.filter((o) => isToday(o.placedAt)).length;
  const salesToday = orders
    .filter((o) => o.status === 'completed' && o.completedAt && isToday(o.completedAt))
    .reduce((a, o) => a + o.total, 0);

  const markReady = async (id: string) => {
    await setOrderStatus(id, 'ready');
    flash(`#${id} marked ready`);
  };
  const complete = async (id: string) => {
    await setOrderStatus(id, 'completed');
    flash(`#${id} handed over`);
  };

  const tiles = [
    { label: 'New tickets', value: String(newTickets.length), sub: `avg wait ${avgWait}m` },
    { label: 'Ready on pass', value: String(readyTickets.length), sub: `oldest ${oldestReady}m` },
    { label: 'Orders today', value: String(ordersToday), sub: '' },
    { label: 'Sales today', value: usd(salesToday), sub: '' },
  ];

  return (
    <div>
      <div style={{ display: 'flex', justifyContent: 'flex-end', marginBottom: 12 }}>
        <SoundToggle />
      </div>
      <div className="ad-kpi" style={{ marginBottom: 20 }}>
        {tiles.map((t) => (
          <div key={t.label} style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: '16px 18px', boxShadow: 'var(--shadow-sm)' }}>
            <div className="text-muted" style={{ fontSize: 12 }}>
              {t.label}
            </div>
            <div style={{ fontFamily: 'var(--font-heading)', fontSize: 24, margin: '5px 0 2px', letterSpacing: '-0.02em' }}>{t.value}</div>
            {t.sub && <div className="text-muted" style={{ fontSize: 12 }}>{t.sub}</div>}
          </div>
        ))}
      </div>

      <div className="ad-board">
        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 16, boxShadow: 'var(--shadow-sm)' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 12 }}>
            <h3 style={{ fontSize: 16, margin: 0 }}>New</h3>
            <span className="tag tag-outline">{newTickets.length}</span>
          </div>
          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            {newTickets.map((o) => (
              <TicketCard key={o.id} order={o} action={{ label: 'Mark ready', onClick: () => markReady(o.id) }} />
            ))}
            {newTickets.length === 0 && (
              <div className="text-muted" style={{ padding: '30px 0', textAlign: 'center', fontSize: 13 }}>
                Nothing waiting.
              </div>
            )}
          </div>
        </div>

        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 16, boxShadow: 'var(--shadow-sm)' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 12 }}>
            <h3 style={{ fontSize: 16, margin: 0 }}>Ready</h3>
            <span className="tag tag-accent">{readyTickets.length}</span>
          </div>
          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            {readyTickets.map((o) => (
              <TicketCard key={o.id} order={o} action={{ label: 'Complete', onClick: () => complete(o.id) }} />
            ))}
            {readyTickets.length === 0 && (
              <div className="text-muted" style={{ padding: '30px 0', textAlign: 'center', fontSize: 13 }}>
                Nothing on the pass.
              </div>
            )}
          </div>
        </div>
      </div>

      {newTickets.length === 0 && readyTickets.length === 0 && orders.length === 0 && (
        <div style={{ textAlign: 'center', padding: '40px 0' }} className="text-muted">
          <CheckCircle style={{ fontSize: 22, marginBottom: 8 }} />
          <div>No tickets yet — start one with Counter order.</div>
          <button className="btn btn-secondary" style={{ marginTop: 12 }} onClick={onCounterOrder}>
            Counter order
          </button>
        </div>
      )}
    </div>
  );
}
