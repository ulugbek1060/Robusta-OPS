import { useEffect, useMemo, useRef, useState } from 'react';
import { BellRinging, CaretLeft, CaretRight } from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { usd } from '../../lib/format';
import { ApiError } from '../../lib/http';
import { startPendingAlarm, stopPendingAlarm } from '../../lib/chime';
import type { Order } from '../../types/order';

/** Cards on one page of the alert grid. */
const PAGE_SIZE = 20;
/** Under this many seconds left, a card turns red. */
const URGENT_SEC = 30;

function secondsLeft(o: Order, now: number): number {
  return o.acceptBy ? Math.max(0, Math.ceil((new Date(o.acceptBy).getTime() - now) / 1000)) : 0;
}

function clock(sec: number): string {
  return `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, '0')}`;
}

/** Ticks once a second while `on`, so the countdowns move. */
function useNow(on: boolean): number {
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    if (!on) return;
    setNow(Date.now());
    const t = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(t);
  }, [on]);
  return now;
}

interface CardProps {
  order: Order;
  now: number;
  busy: boolean;
  confirming: boolean;
  error?: string;
  onAccept: () => void;
  onAskDecline: () => void;
  onBack: () => void;
  onDecline: () => void;
}

function AlertCard({ order, now, busy, confirming, error, onAccept, onAskDecline, onBack, onDecline }: CardProps) {
  const left = secondsLeft(order, now);
  const urgent = left <= URGENT_SEC;

  return (
    <div className={`po-card${urgent ? ' po-urgent' : ''}`}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', gap: 8 }}>
        <span style={{ fontFamily: 'var(--font-heading)', fontSize: 16 }}>#{order.id}</span>
        <span className="po-countdown" title="Time left to accept">
          {clock(left)} left
        </span>
      </div>
      <div style={{ fontSize: 14 }}>{order.customerName}</div>
      {order.customerPhone && (
        <div className="text-muted" style={{ fontSize: 12 }}>
          {order.customerPhone}
        </div>
      )}

      <ul className="po-lines">
        {order.lines.map((l, i) => (
          <li key={i}>
            <span>
              {l.qty} × {l.name}
            </span>
          </li>
        ))}
      </ul>
      {order.note && <div className="po-note">“{order.note}”</div>}

      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginTop: 'auto' }}>
        <span className="text-muted" style={{ fontSize: 12 }}>
          Total
        </span>
        <span style={{ fontFamily: 'var(--font-heading)', fontSize: 15 }}>{usd(order.total)}</span>
      </div>

      {error && <div className="po-error">{error}</div>}

      {confirming ? (
        <div className="po-confirm">
          <div style={{ fontSize: 13 }}>Decline this order? The customer will be told.</div>
          <div style={{ display: 'flex', gap: 8 }}>
            <button className="btn btn-secondary btn-block" onClick={onBack} disabled={busy}>
              Back
            </button>
            <button className="btn btn-danger btn-block" onClick={onDecline} disabled={busy}>
              {busy ? 'Declining…' : 'Decline'}
            </button>
          </div>
        </div>
      ) : (
        <div style={{ display: 'flex', gap: 8 }}>
          <button className="btn btn-secondary btn-block" onClick={onAskDecline} disabled={busy}>
            Cancel order
          </button>
          <button className="btn btn-primary btn-block" onClick={onAccept} disabled={busy}>
            {busy ? 'Accepting…' : 'Accept order'}
          </button>
        </div>
      )}
    </div>
  );
}

/**
 * Mobile-app orders waiting for this branch to accept them, as a grid of alert
 * cards over whatever screen staff are on — 20 to a page, the one closest to
 * timing out first. It rings until the last one is accepted, declined or times
 * out (the server cancels it after 2 minutes; see server/src/lib/orderAcceptance.ts).
 */
export default function PendingOrdersAlert() {
  const { orders, setOrderStatus } = useAdmin();
  const { flash } = useUi();

  const hasPending = orders.some((o) => o.status === 'pending');
  const now = useNow(hasPending);

  const pending = useMemo(
    () =>
      orders
        .filter((o) => o.status === 'pending' && secondsLeft(o, now) > 0)
        .sort((a, b) => ((a.acceptBy ?? '') < (b.acceptBy ?? '') ? -1 : (a.acceptBy ?? '') > (b.acceptBy ?? '') ? 1 : Number(a.id) - Number(b.id))),
    [orders, now]
  );

  const [page, setPage] = useState(0);
  const [busy, setBusy] = useState<Set<string>>(new Set());
  const [confirming, setConfirming] = useState<Set<string>>(new Set());
  const [errors, setErrors] = useState<Record<string, string>>({});
  const [confirmAll, setConfirmAll] = useState(false);
  const [acceptingAll, setAcceptingAll] = useState(false);

  const pageCount = Math.max(1, Math.ceil(pending.length / PAGE_SIZE));
  const current = Math.min(page, pageCount - 1);
  const onPage = pending.slice(current * PAGE_SIZE, (current + 1) * PAGE_SIZE);

  // One alarm for however many orders are waiting. It restarts when a new
  // order arrives, and stops when the grid empties.
  const ids = pending.map((o) => o.id).join(',');
  const seen = useRef(new Set<string>());
  useEffect(() => {
    if (!ids) {
      stopPendingAlarm();
      return;
    }
    const fresh = ids.split(',').some((id) => !seen.current.has(id));
    ids.split(',').forEach((id) => seen.current.add(id));
    if (fresh) startPendingAlarm();
  }, [ids]);
  useEffect(() => stopPendingAlarm, []);

  // Cards that ran out of time — on this clock, or because the server said so.
  const shown = useRef(new Set<string>());
  useEffect(() => {
    const visible = new Set(pending.map((o) => o.id));
    for (const id of shown.current) {
      if (visible.has(id)) continue;
      const o = orders.find((x) => x.id === id);
      if (o && ((o.status === 'pending' && secondsLeft(o, now) === 0) || o.cancelReason === 'timeout')) {
        flash(`#${id} expired — not accepted in 2 minutes`);
      }
    }
    shown.current = visible;
  }, [pending, orders, now, flash]);

  if (pending.length === 0) return null;

  const mark = (setter: typeof setBusy, id: string, on: boolean) =>
    setter((prev) => {
      const next = new Set(prev);
      if (on) next.add(id);
      else next.delete(id);
      return next;
    });
  const setError = (id: string, message?: string) =>
    setErrors((prev) => {
      const next = { ...prev };
      if (message) next[id] = message;
      else delete next[id];
      return next;
    });

  /** 'ok', 'expired' (already reported by the expiry flash), or 'failed'. */
  const run = async (id: string, status: 'new' | 'cancelled'): Promise<'ok' | 'expired' | 'failed'> => {
    mark(setBusy, id, true);
    setError(id);
    try {
      await setOrderStatus(id, status);
      return 'ok';
    } catch (err) {
      if (err instanceof ApiError && err.code === 'ORDER_EXPIRED') return 'expired';
      setError(id, err instanceof Error ? err.message : 'Something went wrong');
      return 'failed';
    } finally {
      mark(setBusy, id, false);
    }
  };

  const accept = async (id: string) => {
    if ((await run(id, 'new')) === 'ok') flash(`#${id} accepted`);
  };
  const decline = async (id: string) => {
    if ((await run(id, 'cancelled')) === 'ok') flash(`#${id} declined`);
    mark(setConfirming, id, false);
  };

  const acceptAll = async () => {
    setConfirmAll(false);
    setAcceptingAll(true);
    const tally = { ok: 0, expired: 0, failed: 0 };
    // One by one, so a failure stays on its own card and the rest still go through.
    for (const o of onPage) {
      if (busy.has(o.id)) continue;
      tally[await run(o.id, 'new')] += 1;
    }
    setAcceptingAll(false);
    flash([`${tally.ok} accepted`, tally.expired && `${tally.expired} expired`, tally.failed && `${tally.failed} failed`].filter(Boolean).join(', '));
  };

  const urgentOn = (p: number) => pending.slice(p * PAGE_SIZE, (p + 1) * PAGE_SIZE).filter((o) => secondsLeft(o, now) <= URGENT_SEC).length;

  return (
    <div className="po-overlay" role="alertdialog" aria-modal="true" aria-labelledby="po-title">
      <div className="po-panel">
        <div className="po-head">
          <BellRinging weight="fill" className="po-bell" />
          <div style={{ flex: 1, minWidth: 0 }}>
            <h3 id="po-title" style={{ margin: 0, fontSize: 18 }}>
              {pending.length === 1 ? '1 order waiting' : `${pending.length} orders waiting`}
              {pageCount > 1 && (
                <span className="text-muted" style={{ fontSize: 14, fontWeight: 400 }}>
                  {' '}
                  · page {current + 1} of {pageCount}
                </span>
              )}
            </h3>
            <div className="text-muted" style={{ fontSize: 12 }}>
              Accept or cancel each order. Orders not accepted in 2 minutes are cancelled and the customer is asked to try again.
            </div>
          </div>
          {onPage.length > 1 &&
            (confirmAll ? (
              <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
                <span style={{ fontSize: 13 }}>Accept {onPage.length} orders?</span>
                <button className="btn btn-secondary" onClick={() => setConfirmAll(false)}>
                  Back
                </button>
                <button className="btn btn-primary" onClick={() => void acceptAll()}>
                  Accept {onPage.length}
                </button>
              </div>
            ) : (
              <button className="btn btn-primary" onClick={() => setConfirmAll(true)} disabled={acceptingAll}>
                {acceptingAll ? 'Accepting…' : 'Accept all on this page'}
              </button>
            ))}
        </div>

        <div className="po-grid">
          {onPage.map((o) => (
            <AlertCard
              key={o.id}
              order={o}
              now={now}
              busy={busy.has(o.id)}
              confirming={confirming.has(o.id)}
              error={errors[o.id]}
              onAccept={() => void accept(o.id)}
              onAskDecline={() => mark(setConfirming, o.id, true)}
              onBack={() => mark(setConfirming, o.id, false)}
              onDecline={() => void decline(o.id)}
            />
          ))}
        </div>

        {pageCount > 1 && (
          <div className="po-pages">
            <button className="btn btn-ghost btn-icon" onClick={() => setPage(current - 1)} disabled={current === 0} title="Previous page">
              <CaretLeft />
            </button>
            {Array.from({ length: pageCount }, (_, p) => {
              const urgent = urgentOn(p);
              return (
                <button key={p} className={p === current ? 'btn btn-primary' : 'btn btn-secondary'} onClick={() => setPage(p)}>
                  {p + 1}
                  {urgent > 0 && <span className="po-badge">{urgent} urgent</span>}
                </button>
              );
            })}
            <button className="btn btn-ghost btn-icon" onClick={() => setPage(current + 1)} disabled={current === pageCount - 1} title="Next page">
              <CaretRight />
            </button>
          </div>
        )}
      </div>
    </div>
  );
}
