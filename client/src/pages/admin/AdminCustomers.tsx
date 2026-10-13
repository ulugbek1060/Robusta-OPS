import { useState } from 'react';
import { useAdmin } from './AdminContext';
import { api } from '../../lib/api';
import { usePagedList } from './usePagedList';
import Pagination from './Pagination';
import CustomerDetailPanel from './CustomerDetailPanel';
import type { Customer } from '../../types/customer';
import { sum } from '../../lib/format';
import { useT } from '../../i18n/I18nContext';

export default function AdminCustomers() {
  const { orders, q, setQ } = useAdmin();
  const { t } = useT();
  const [selectedId, setSelectedId] = useState<string | null>(null);

  const paged = usePagedList<Customer>((page, limit) => api.listCustomers({ page, limit, q: q.trim() || undefined }), [q], { debounceMs: 250 });

  const rows = paged.docs;
  const selected = rows.find((c) => c.id === selectedId) || null;

  const spentFor = (customerId: string) => orders.filter((o) => o.customerId === customerId && o.status === 'completed').reduce((a, o) => a + o.total, 0);
  const ordersFor = (customerId: string) => orders.filter((o) => o.customerId === customerId).length;
  const lastOrderFor = (customerId: string) => {
    const own = orders.filter((o) => o.customerId === customerId).sort((a, b) => (a.placedAt < b.placedAt ? 1 : -1));
    return own[0]?.placedAt.slice(0, 10) || '—';
  };

  return (
    <div style={{ display: 'flex', gap: 16, alignItems: 'flex-start' }}>
      <div style={{ flex: 1, minWidth: 0 }}>
        <div style={{ display: 'flex', gap: 9, flexWrap: 'wrap', alignItems: 'center', marginBottom: 16 }}>
          <input className="input" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('customers.search')} style={{ width: 'auto', minWidth: 260 }} />
        </div>
        <div className="ad-scroll" style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)', padding: '4px 16px 12px' }}>
          <table className="table" style={{ minWidth: 720 }}>
            <thead>
              <tr>
                <th>{t('col.customer')}</th>
                <th>{t('col.phone')}</th>
                <th>{t('col.orders')}</th>
                <th>{t('col.spent')}</th>
                <th>{t('col.points')}</th>
                <th>{t('col.lastOrder')}</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((c) => {
                const active = c.id === selectedId;
                return (
                  <tr key={c.id} onClick={() => setSelectedId(c.id)} style={{ cursor: 'pointer', background: active ? 'color-mix(in srgb, var(--color-accent) 6%, transparent)' : undefined }}>
                    <td style={{ fontSize: 14, fontFamily: 'var(--font-heading)' }}>{c.name}</td>
                    <td style={{ fontSize: 13 }}>{c.phone}</td>
                    <td style={{ fontSize: 13 }}>{ordersFor(c.id)}</td>
                    <td style={{ fontSize: 13, whiteSpace: 'nowrap' }}>{sum(spentFor(c.id))}</td>
                    <td>
                      <span className="tag tag-teal">{t('common.pts', { n: c.loyaltyPoints })}</span>
                    </td>
                    <td className="text-muted" style={{ fontSize: 12 }}>
                      {lastOrderFor(c.id)}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
          {rows.length === 0 && (
            <div className="text-muted" style={{ padding: 40, textAlign: 'center', fontSize: 14 }}>
              {paged.loading ? t('customers.loading') : t('customers.empty')}
            </div>
          )}
          <Pagination {...paged} onPage={paged.setPage} onLimit={paged.setLimit} />
        </div>
      </div>

      {selected && <CustomerDetailPanel customer={selected} onClose={() => setSelectedId(null)} />}
    </div>
  );
}
