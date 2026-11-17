import { useState } from 'react';
import { X } from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { api } from '../../lib/api';
import { orderItemsSummary, STATUS_TAG_CLASS } from '../../lib/adminCalc';
import { sum } from '../../lib/format';
import { intlLocale } from '../../i18n/lang';
import type { Order, OrderStatus } from '../../types/order';
import OrderDetailPanel from './OrderDetailPanel';
import Pagination from './Pagination';
import { usePagedList } from './usePagedList';
import { useT } from '../../i18n/I18nContext';
import type { MsgKey } from '../../i18n/en';

const STATUSES: OrderStatus[] = ['pending', 'new', 'ready', 'completed', 'cancelled'];

export default function AdminOrderHistory() {
  const { orders, q, setQ, setOrderStatus } = useAdmin();
  const { flash } = useUi();
  const { t, lang } = useT();
  const [status, setStatus] = useState<OrderStatus | 'All'>('All');
  const [from, setFrom] = useState('');
  const [to, setTo] = useState('');
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [cancellingId, setCancellingId] = useState<string | null>(null);

  const paged = usePagedList<Order>(
    (page, limit) =>
      api.listOrders({
        page,
        limit,
        q: q.trim() || undefined,
        status: status === 'All' ? undefined : status,
        from: from || undefined,
        to: to || undefined,
      }),
    [q, status, from, to],
    { debounceMs: 250 }
  );

  const rows = paged.docs;
  const selected = selectedId ? orders.find((o) => o.id === selectedId) || rows.find((o) => o.id === selectedId) || null : null;

  const cancel = async (o: Order, e: React.MouseEvent) => {
    e.stopPropagation();
    setCancellingId(o.id);
    try {
      await setOrderStatus(o.id, 'cancelled');
      flash(t('live.cancelled', { id: o.id }));
    } finally {
      setCancellingId(null);
    }
  };

  const clearDates = () => {
    setFrom('');
    setTo('');
  };

  const totals = [
    { k: t('history.matching'), v: paged.totalDocs.toLocaleString(intlLocale(lang)) },
    { k: t('history.revenuePage'), v: sum(rows.filter((o) => o.status === 'completed').reduce((a, o) => a + o.total, 0)) },
    { k: t('status.completed'), v: String(rows.filter((o) => o.status === 'completed').length) },
    { k: t('status.cancelled'), v: String(rows.filter((o) => o.status === 'cancelled').length) },
  ];

  return (
    <div style={{ display: 'flex', gap: 16, alignItems: 'flex-start' }}>
      <div style={{ flex: 1, minWidth: 0 }}>
        <div style={{ display: 'flex', gap: 9, flexWrap: 'wrap', alignItems: 'center', marginBottom: 12 }}>
          <input className="input" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('history.search')} style={{ width: 'auto', minWidth: 260 }} />
          {(['All', ...STATUSES] as const).map((s) => {
            const on = status === s;
            return (
              <button
                key={s}
                onClick={() => setStatus(s)}
                style={{
                  cursor: 'pointer',
                  fontSize: 13,
                  padding: '7px 13px',
                  borderRadius: 'var(--radius-md)',
                  background: on ? 'var(--color-accent-100)' : 'var(--color-surface)',
                  color: on ? 'var(--color-accent-400)' : 'color-mix(in srgb, var(--color-text) 70%, transparent)',
                  border: `1px solid ${on ? 'var(--color-accent)' : 'var(--color-divider)'}`,
                }}
              >
                {s === 'All' ? t('history.allStatuses') : t(`status.${s}`)}
              </button>
            );
          })}
        </div>

        <div style={{ display: 'flex', gap: 9, flexWrap: 'wrap', alignItems: 'center', marginBottom: 16 }}>
          <span className="text-muted" style={{ fontSize: 12 }}>
            {t('history.between')}
          </span>
          <input className="input" type="date" value={from} onChange={(e) => setFrom(e.target.value)} style={{ width: 'auto' }} />
          <span className="text-muted" style={{ fontSize: 12 }}>
            {t('history.and')}
          </span>
          <input className="input" type="date" value={to} onChange={(e) => setTo(e.target.value)} style={{ width: 'auto' }} />
          {(from || to) && (
            <button className="btn btn-ghost btn-icon" onClick={clearDates} title={t('history.clearDates')}>
              <X />
            </button>
          )}
        </div>

        <div className="ad-scroll" style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)', padding: '4px 16px 12px' }}>
          <table className="table" style={{ minWidth: 860 }}>
            <thead>
              <tr>
                <th>{t('col.ticket')}</th>
                <th>{t('col.customer')}</th>
                <th>{t('col.channel')}</th>
                <th>{t('col.items')}</th>
                <th>{t('col.total')}</th>
                <th>{t('col.status')}</th>
                <th></th>
              </tr>
            </thead>
            <tbody>
              {rows.map((o) => {
                const active = o.id === selectedId;
                const canCancel = o.status === 'new' || o.status === 'ready';
                return (
                  <tr key={o.id} onClick={() => setSelectedId(o.id)} style={{ cursor: 'pointer', background: active ? 'color-mix(in srgb, var(--color-accent) 6%, transparent)' : undefined }}>
                    <td>
                      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 14 }}>#{o.id}</div>
                      <div className="text-muted" style={{ fontSize: 12 }}>
                        {o.placedAt.slice(0, 10)}
                      </div>
                    </td>
                    <td style={{ fontSize: 13 }}>
                      {o.customerName}
                      <div className="text-muted" style={{ fontSize: 12 }}>
                        {o.customerPhone || '—'}
                      </div>
                    </td>
                    <td>
                      <span className="tag tag-neutral">{t(`channel.${o.channel}`)}</span>
                    </td>
                    <td style={{ fontSize: 13, maxWidth: 220 }}>{orderItemsSummary(o, (id) => t(`grind.${id}` as MsgKey))}</td>
                    <td style={{ fontSize: 14, whiteSpace: 'nowrap' }}>{sum(o.total)}</td>
                    <td>
                      <span className={`tag ${STATUS_TAG_CLASS[o.status]}`}>
                        {t(`status.${o.status}`)}
                      </span>
                    </td>
                    <td>
                      {canCancel && (
                        <button className="btn btn-ghost" style={{ fontSize: 12 }} onClick={(e) => cancel(o, e)} disabled={cancellingId === o.id}>
                          {cancellingId === o.id ? t('history.cancelling') : t('common.cancel')}
                        </button>
                      )}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
          {rows.length === 0 && (
            <div className="text-muted" style={{ padding: 40, textAlign: 'center', fontSize: 14 }}>
              {paged.loading ? t('history.loading') : t('history.empty')}
            </div>
          )}
          <Pagination {...paged} onPage={paged.setPage} onLimit={paged.setLimit} />
        </div>

        <div style={{ display: 'flex', gap: 26, flexWrap: 'wrap', marginTop: 16, padding: '16px 20px', background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)' }}>
          {totals.map((total) => (
            <div key={total.k}>
              <div className="text-muted" style={{ fontSize: 12 }}>
                {total.k}
              </div>
              <div style={{ fontFamily: 'var(--font-heading)', fontSize: 20 }}>{total.v}</div>
            </div>
          ))}
        </div>
      </div>

      {selected && <OrderDetailPanel order={selected} onClose={() => setSelectedId(null)} />}
    </div>
  );
}
