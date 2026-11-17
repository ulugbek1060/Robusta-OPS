import { useEffect, useState, useSyncExternalStore } from 'react';
import { CheckCircle, SpeakerHigh, SpeakerSlash, X } from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { isToday, minutesSince, orderItemsSummary } from '../../lib/adminCalc';
import { sum } from '../../lib/format';
import { enableSound, getSoundState, muteSound, subscribeSound } from '../../lib/chime';
import type { Order } from '../../types/order';
import { useT } from '../../i18n/I18nContext';
import type { MsgKey } from '../../i18n/en';
import PickupTag, { dueAt } from '../../components/PickupTag';

function TicketCard({ order, action }: { order: Order; action: { label: string; onClick: () => void } }) {
  const { flash } = useUi();
  const { t } = useT();
  const { setOrderStatus } = useAdmin();
  const [busy, setBusy] = useState(false);

  const cancel = async () => {
    setBusy(true);
    try {
      await setOrderStatus(order.id, 'cancelled');
      flash(t('live.cancelled', { id: order.id }));
    } finally {
      setBusy(false);
    }
  };

  const minutes = minutesSince(order.status === 'ready' && order.readyAt ? order.readyAt : order.placedAt);

  return (
    <div style={{ background: 'var(--color-bg)', borderRadius: 'var(--radius-md)', padding: 14, animation: 'adFade .2s ease both' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 4 }}>
        <span style={{ fontFamily: 'var(--font-heading)', fontSize: 14 }}>#{order.id}</span>
        <span className="tag tag-neutral">{t(`channel.${order.channel}`)}</span>
      </div>
      <div style={{ fontSize: 14, marginBottom: 2 }}>{order.customerName}</div>
      {order.status !== 'ready' && order.pickupAt && (
        <div style={{ marginBottom: 2 }}>
          <PickupTag order={order} />
        </div>
      )}
      <div className="text-muted" style={{ fontSize: 12, marginBottom: 8 }}>
        {orderItemsSummary(order, (id) => t(`grind.${id}` as MsgKey))}
      </div>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 10 }}>
        <span className="text-muted" style={{ fontSize: 12 }}>
          {t('live.minAgo', { n: minutes })}
        </span>
        <span style={{ fontFamily: 'var(--font-heading)', fontSize: 14 }}>{sum(order.total)}</span>
      </div>
      <div style={{ display: 'flex', gap: 8 }}>
        <button className="btn btn-primary btn-block" onClick={action.onClick} disabled={busy}>
          {action.label}
        </button>
        <button className="btn btn-ghost btn-icon" onClick={cancel} disabled={busy} title={t('action.cancelTicket')}>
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
  const { t } = useT();
  const state = useSyncExternalStore(subscribeSound, getSoundState);
  if (state === 'on') {
    return (
      <button className="btn btn-ghost" onClick={muteSound} title={t('live.muteTitle')}>
        <SpeakerHigh /> {t('live.soundOn')}
      </button>
    );
  }
  return (
    <button className={state === 'locked' ? 'btn btn-primary' : 'btn btn-secondary'} onClick={() => void enableSound()} title={t('live.enableTitle')}>
      <SpeakerSlash /> {t('live.enableSound')}
    </button>
  );
}

/** One lane of the board — New or Ready — oldest ticket first. */
function TicketColumn({
  title,
  tagClass,
  tickets,
  empty,
  action,
}: {
  title: string;
  tagClass: string;
  tickets: Order[];
  empty: string;
  action: { label: string; run: (id: string) => void };
}) {
  return (
    <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 16, boxShadow: 'var(--shadow-sm)' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 12 }}>
        <h3 style={{ fontSize: 16, margin: 0 }}>{title}</h3>
        <span className={`tag ${tagClass}`}>{tickets.length}</span>
      </div>
      <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
        {tickets.map((o) => (
          <TicketCard key={o.id} order={o} action={{ label: action.label, onClick: () => action.run(o.id) }} />
        ))}
        {tickets.length === 0 && (
          <div className="text-muted" style={{ padding: '30px 0', textAlign: 'center', fontSize: 13 }}>
            {empty}
          </div>
        )}
      </div>
    </div>
  );
}

const byPlaced = (a: Order, b: Order) => (a.placedAt < b.placedAt ? -1 : 1);
/** New tickets in the order they are due: a scheduled one waits its turn. */
const byDue = (a: Order, b: Order) => (dueAt(a) < dueAt(b) ? -1 : 1);

export default function AdminLiveOrders({ onCounterOrder }: { onCounterOrder: () => void }) {
  const { orders, setOrderStatus, q } = useAdmin();
  const { flash } = useUi();
  const { t } = useT();

  // Redraw every 30 s so "min ago" and "min left" follow the clock.
  const [, setTick] = useState(0);
  useEffect(() => {
    const id = window.setInterval(() => setTick((n) => n + 1), 30_000);
    return () => window.clearInterval(id);
  }, []);

  const query = q.toLowerCase().trim();
  const matches = (o: Order) => !query || `${o.id} ${o.customerName} ${o.customerPhone}`.toLowerCase().includes(query);

  const newTickets = orders.filter((o) => o.status === 'new' && matches(o)).sort(byDue);
  const readyTickets = orders.filter((o) => o.status === 'ready' && matches(o)).sort(byPlaced);

  const avgWait = newTickets.length ? Math.round(newTickets.reduce((a, o) => a + minutesSince(o.placedAt), 0) / newTickets.length) : 0;
  const oldestReady = readyTickets.length ? Math.max(...readyTickets.map((o) => minutesSince(o.readyAt || o.placedAt))) : 0;
  const ordersToday = orders.filter((o) => isToday(o.placedAt)).length;
  const salesToday = orders
    .filter((o) => o.status === 'completed' && o.completedAt && isToday(o.completedAt))
    .reduce((a, o) => a + o.total, 0);

  const markReady = async (id: string) => {
    await setOrderStatus(id, 'ready');
    flash(t('live.markedReady', { id }));
  };
  const complete = async (id: string) => {
    await setOrderStatus(id, 'completed');
    flash(t('live.handedOver', { id }));
  };

  const tiles = [
    { label: t('live.newTickets'), value: String(newTickets.length), sub: t('live.avgWait', { n: avgWait }) },
    { label: t('live.readyOnPass'), value: String(readyTickets.length), sub: t('live.oldest', { n: oldestReady }) },
    { label: t('live.ordersToday'), value: String(ordersToday), sub: '' },
    { label: t('live.salesToday'), value: sum(salesToday), sub: '' },
  ];

  return (
    <div>
      <div style={{ display: 'flex', justifyContent: 'flex-end', marginBottom: 12 }}>
        <SoundToggle />
      </div>
      <div className="ad-kpi" style={{ marginBottom: 20 }}>
        {tiles.map((tile) => (
          <div key={tile.label} style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: '16px 18px', boxShadow: 'var(--shadow-sm)' }}>
            <div className="text-muted" style={{ fontSize: 12 }}>
              {tile.label}
            </div>
            <div style={{ fontFamily: 'var(--font-heading)', fontSize: 24, margin: '5px 0 2px', letterSpacing: '-0.02em' }}>{tile.value}</div>
            {tile.sub && <div className="text-muted" style={{ fontSize: 12 }}>{tile.sub}</div>}
          </div>
        ))}
      </div>

      <div className="ad-board">
        <TicketColumn title={t('status.new')} tagClass="tag-outline" tickets={newTickets} empty={t('live.emptyNew')} action={{ label: t('action.markReady'), run: markReady }} />
        <TicketColumn title={t('status.ready')} tagClass="tag-accent" tickets={readyTickets} empty={t('live.emptyReady')} action={{ label: t('action.complete'), run: complete }} />
      </div>

      {newTickets.length === 0 && readyTickets.length === 0 && orders.length === 0 && (
        <div style={{ textAlign: 'center', padding: '40px 0' }} className="text-muted">
          <CheckCircle style={{ fontSize: 22, marginBottom: 8 }} />
          <div>{t('live.noTickets')}</div>
          <button className="btn btn-secondary" style={{ marginTop: 12 }} onClick={onCounterOrder}>
            {t('admin.counterOrder')}
          </button>
        </div>
      )}
    </div>
  );
}
