import { useEffect, useState } from 'react';
import { DownloadSimple } from '@phosphor-icons/react';
import type { Page } from '../../lib/paged';
import type { StockMove, StockReason } from '../../types/product';
import { errorMessage } from '../../lib/http';
import { useT } from '../../i18n/I18nContext';
import Pagination from '../../pages/admin/Pagination';
import DateRangePicker, { useDateRange } from '../DateRangePicker';
import { sum } from '../../lib/format';

const REASONS: StockReason[] = ['receive', 'sale', 'return', 'writeoff', 'adjust', 'cost_fix'];

export interface MovesQuery {
  page: number;
  limit: number;
  reason?: string;
  branchId?: string;
  from?: string;
  to?: string;
}

/**
 * Every change to a shelf count, newest first (docs/products.md). The owner
 * panel passes its branches to filter by; the branch panel shows its own only.
 */
export default function StockMoves({
  load,
  csvUrl,
  branches,
  reloadKey = 0,
}: {
  load: (q: MovesQuery) => Promise<Page<StockMove> & { canSeeCosts?: boolean }>;
  csvUrl: (q: { reason?: string; branchId?: string; from?: string; to?: string }) => string;
  branches?: { id: string; name: string }[];
  reloadKey?: number;
}) {
  const { t } = useT();
  const [page, setPage] = useState(1);
  const [limit, setLimit] = useState(25);
  const [reason, setReason] = useState('');
  const [branchId, setBranchId] = useState('');
  const [range, setRange] = useDateRange();
  const [data, setData] = useState<(Page<StockMove> & { canSeeCosts?: boolean }) | null>(null);
  const [error, setError] = useState('');

  useEffect(() => {
    let live = true;
    load({ page, limit, reason: reason || undefined, branchId: branchId || undefined, ...range })
      .then((d) => live && setData(d))
      .catch((err) => live && setError(errorMessage(err, t('common.somethingWrong'))));
    return () => {
      live = false;
    };
  }, [load, page, limit, reason, branchId, reloadKey, t, range]);
  const costs = !!data?.canSeeCosts;

  const branchName = (id: string) => branches?.find((b) => b.id === id)?.name ?? id;

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
      <DateRangePicker
        value={range}
        onChange={(r) => {
          setRange(r);
          setPage(1);
        }}
      />
      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
        {branches && (
          <select className="input" style={{ width: 'auto' }} value={branchId} onChange={(e) => { setBranchId(e.target.value); setPage(1); }}>
            <option value="">{t('moves.allBranches')}</option>
            {branches.map((b) => (
              <option key={b.id} value={b.id}>
                {b.name}
              </option>
            ))}
          </select>
        )}
        <select className="input" style={{ width: 'auto' }} value={reason} onChange={(e) => { setReason(e.target.value); setPage(1); }}>
          <option value="">{t('moves.allReasons')}</option>
          {REASONS.map((r) => (
            <option key={r} value={r}>
              {t(`reason.${r}`)}
            </option>
          ))}
        </select>
        <a className="btn btn-secondary" style={{ gap: 6, marginLeft: 'auto' }} href={csvUrl({ reason: reason || undefined, branchId: branchId || undefined, ...range })}>
          <DownloadSimple /> {t('moves.csv')}
        </a>
      </div>

      {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}

      <div className="ad-scroll" style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)' }}>
        <table className="table" style={{ minWidth: costs ? 1000 : 760 }}>
          <thead>
            <tr>
              <th>{t('moves.when')}</th>
              {branches && <th>{t('moves.branch')}</th>}
              <th>{t('moves.what')}</th>
              <th>{t('moves.reason')}</th>
              <th style={{ textAlign: 'right' }}>{t('moves.change')}</th>
              <th style={{ textAlign: 'right' }}>{t('moves.after')}</th>
              <th style={{ textAlign: 'right' }}>{t('moves.price')}</th>
              {costs && <th style={{ textAlign: 'right' }}>{t('moves.cost')}</th>}
              <th>{t('moves.by')}</th>
              <th>{t('moves.note')}</th>
            </tr>
          </thead>
          <tbody>
            {data?.docs.map((m) => (
              <tr key={m.id}>
                <td style={{ whiteSpace: 'nowrap' }}>{new Date(m.at).toLocaleString()}</td>
                {branches && <td>{branchName(m.branchId)}</td>}
                <td>
                  {m.productName} <span className="text-muted">· {m.variantLabel}</span>
                </td>
                <td>
                  <span className={`tag ${m.reason === 'cost_fix' ? 'tag-outline' : m.delta > 0 ? 'tag-teal' : m.reason === 'writeoff' ? 'tag-danger' : 'tag-neutral'}`}>{t(`reason.${m.reason}`)}</span>
                </td>
                <td style={{ textAlign: 'right', fontFamily: 'var(--font-heading)', color: m.delta > 0 ? 'var(--color-green-ink)' : undefined }}>
                  {m.delta > 0 ? `+${m.delta}` : m.delta}
                </td>
                <td style={{ textAlign: 'right' }}>{m.qtyAfter}</td>
                <td style={{ textAlign: 'right', whiteSpace: 'nowrap' }}>{m.unitPrice ? sum(m.unitPrice) : ''}</td>
                {costs && (
                  <td style={{ textAlign: 'right', whiteSpace: 'nowrap' }} title={m.costTotal != null ? sum(Math.abs(m.costTotal)) : undefined}>
                    {m.unitCost != null ? sum(m.unitCost) : '—'}
                  </td>
                )}
                <td>{m.byName}</td>
                <td className="text-muted">
                  {m.orderId ? t('moves.order', { id: m.orderId }) : m.note}
                  {(m.supplier || m.invoiceNo) && <div style={{ fontSize: 12 }}>{[m.supplier, m.invoiceNo].filter(Boolean).join(' · ')}</div>}
                </td>
              </tr>
            ))}
            {data && data.docs.length === 0 && (
              <tr>
                <td colSpan={(branches ? 9 : 8) + (costs ? 1 : 0)} className="text-muted" style={{ textAlign: 'center', padding: 28 }}>
                  {t('moves.empty')}
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
      {data && data.totalDocs > 10 && <Pagination {...data} onPage={setPage} onLimit={(n) => { setLimit(n); setPage(1); }} />}
    </div>
  );
}
