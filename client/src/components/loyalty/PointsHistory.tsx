import { useEffect, useState } from 'react';
import { DownloadSimple } from '@phosphor-icons/react';
import type { Page } from '../../lib/paged';
import { POINTS_REASONS, type PointsMove, type PointsQuery } from '../../types/loyalty';
import { errorMessage } from '../../lib/http';
import { useT } from '../../i18n/I18nContext';
import Pagination from '../../pages/admin/Pagination';
import DateRangePicker, { useDateRange } from '../DateRangePicker';
import { sum } from '../../lib/format';

/** Reasons that exist today; the rest arrive with redeeming and bonuses. */
const REASONS = POINTS_REASONS.filter((r) => r === 'opening' || r === 'earn' || r === 'manual');

const TAG: Record<PointsMove['reason'], string> = {
  opening: 'tag-outline',
  earn: 'tag-teal',
  manual: 'tag-neutral',
  redeem: 'tag-neutral',
  refund: 'tag-teal',
  signup: 'tag-teal',
  birthday: 'tag-teal',
  expire: 'tag-danger',
};

/**
 * Every change to a loyalty balance, newest first (docs/loyalty-points.md).
 * The owner passes branches to filter by.
 */
export default function PointsHistory({
  load,
  csvUrl,
  branches,
}: {
  load: (q: PointsQuery) => Promise<Page<PointsMove>>;
  csvUrl: (q: Omit<PointsQuery, 'page' | 'limit'>) => string;
  branches?: { id: string; name: string }[];
}) {
  const { t } = useT();
  const [page, setPage] = useState(1);
  const [limit, setLimit] = useState(25);
  const [reason, setReason] = useState('');
  const [branchId, setBranchId] = useState('');
  const [range, setRange] = useDateRange();
  const [data, setData] = useState<Page<PointsMove> | null>(null);
  const [error, setError] = useState('');

  const filters = { reason: reason || undefined, branchId: branchId || undefined, ...range };
  useEffect(() => {
    let live = true;
    load({ page, limit, ...filters })
      .then((d) => {
        if (!live) return;
        setData(d);
        setError('');
      })
      .catch((err) => live && setError(errorMessage(err, t('common.somethingWrong'))));
    return () => {
      live = false;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [load, page, limit, reason, branchId, range.from, range.to, t]);

  const branchName = (id: string) => branches?.find((b) => b.id === id)?.name ?? id;
  const columns = branches ? 8 : 7;

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
      <DateRangePicker
        value={range}
        onChange={(r) => {
          setRange(r);
          setPage(1);
        }}
      />
      <div className="ow-shop-toolbar">
        {branches && (
          <select className="input" value={branchId} onChange={(e) => { setBranchId(e.target.value); setPage(1); }}>
            <option value="">{t('moves.allBranches')}</option>
            {branches.map((b) => (
              <option key={b.id} value={b.id}>
                {b.name}
              </option>
            ))}
          </select>
        )}
        <select className="input" value={reason} onChange={(e) => { setReason(e.target.value); setPage(1); }}>
          <option value="">{t('moves.allReasons')}</option>
          {REASONS.map((r) => (
            <option key={r} value={r}>
              {t(`points.reason.${r}`)}
            </option>
          ))}
        </select>
        <a className="btn btn-secondary ml-auto" href={csvUrl(filters)}>
          <DownloadSimple /> {t('moves.csv')}
        </a>
      </div>

      {error && <div className="fs-13" style={{ color: 'var(--color-accent-300)' }}>{error}</div>}

      <div className="ad-scroll surface" style={{ borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)' }}>
        <table className="table" style={{ minWidth: 820 }}>
          <thead>
            <tr>
              <th>{t('moves.when')}</th>
              {branches && <th>{t('moves.branch')}</th>}
              <th>{t('col.customer')}</th>
              <th>{t('moves.reason')}</th>
              <th className="text-right">{t('moves.change')}</th>
              <th className="text-right">{t('moves.after')}</th>
              <th>{t('moves.by')}</th>
              <th>{t('moves.note')}</th>
            </tr>
          </thead>
          <tbody>
            {data?.docs.map((m) => (
              <tr key={m.id}>
                <td className="nowrap">{new Date(m.at).toLocaleString()}</td>
                {branches && <td>{branchName(m.branchId)}</td>}
                <td>{m.customerName || m.customerId}</td>
                <td>
                  <span className={`tag ${TAG[m.reason]}`}>{t(`points.reason.${m.reason}`)}</span>
                </td>
                <td className="text-right" style={{ fontFamily: 'var(--font-heading)', color: m.delta > 0 ? 'var(--color-green-ink)' : undefined }}>
                  {m.delta > 0 ? `+${m.delta}` : m.delta}
                </td>
                <td className="text-right">{m.balanceAfter}</td>
                <td>{m.byName}</td>
                <td className="text-muted">
                  {m.orderId ? t('moves.order', { id: m.orderId }) : m.note}
                  {m.rule && <div className="fs-12">{t('points.ruleNote', { sum: sum(m.rule.earnPer) })}</div>}
                </td>
              </tr>
            ))}
            {data && data.docs.length === 0 && (
              <tr>
                <td colSpan={columns} className="text-muted" style={{ textAlign: 'center', padding: 28 }}>
                  {t('points.empty')}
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
