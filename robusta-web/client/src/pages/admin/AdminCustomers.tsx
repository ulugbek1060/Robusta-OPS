import { useState } from 'react';
import { useAdmin } from './AdminContext';
import { api } from '../../lib/api';
import { usePagedList } from './usePagedList';
import Pagination from './Pagination';
import CustomerDetailPanel from './CustomerDetailPanel';
import type { CustomerRow } from '../../types/customer';
import { sum } from '../../lib/format';
import { useT } from '../../i18n/I18nContext';
import { formatPhone } from '../../lib/phone';

export default function AdminCustomers() {
  const { q, setQ } = useAdmin();
  const { t } = useT();
  const [selectedId, setSelectedId] = useState<string | null>(null);

  // One page at a time; each row carries its own order stats from the server.
  const paged = usePagedList<CustomerRow>((page, limit) => api.listCustomers({ page, limit, q: q.trim() || undefined }), [q], { debounceMs: 250 });

  const rows = paged.docs;
  const selected = rows.find((c) => c.id === selectedId) || null;


  return (
    <div className="split">
      <div className="split-main">
        <div style={{ display: 'flex', gap: 9, flexWrap: 'wrap', alignItems: 'center', marginBottom: 16 }}>
          <input className="input toolbar-search" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('customers.search')} />
        </div>
        <div className="table-card">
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
                  <tr key={c.id} onClick={() => setSelectedId(c.id)} className={`is-clickable${active ? ' is-selected' : ''}`}>
                    <td style={{ fontSize: 14, fontFamily: 'var(--font-heading)' }}>{c.name}</td>
                    <td className="fs-13">{formatPhone(c.phone)}</td>
                    <td className="fs-13">{c.orderCount ?? 0}</td>
                    <td className="fs-13 nowrap">{sum(c.spent ?? 0)}</td>
                    <td>
                      <span className="tag tag-teal">{t('common.pts', { n: c.loyaltyPoints })}</span>
                    </td>
                    <td className="text-muted fs-12">
                      {c.lastOrderAt?.slice(0, 10) || '—'}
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

      {selected && <CustomerDetailPanel customer={selected} onClose={() => setSelectedId(null)} onChanged={paged.reload} />}
    </div>
  );
}
