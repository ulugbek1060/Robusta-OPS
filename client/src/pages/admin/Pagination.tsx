import { CaretLeft, CaretRight } from '@phosphor-icons/react';
import { useT } from '../../i18n/I18nContext';
import { intlLocale } from '../../i18n/lang';

const PAGE_SIZES = [10, 25, 50, 100];

/**
 * Page controls for a server-paged table. Shows which slice of the whole set
 * is on screen, so "3 rows" never gets mistaken for "3 rows exist".
 */
export default function Pagination({
  page,
  totalPages,
  totalDocs,
  limit,
  hasPrevPage,
  hasNextPage,
  loading,
  onPage,
  onLimit,
}: {
  page: number;
  totalPages: number;
  totalDocs: number;
  limit: number;
  hasPrevPage: boolean;
  hasNextPage: boolean;
  loading?: boolean;
  onPage: (p: number) => void;
  onLimit: (n: number) => void;
}) {
  const { t, lang } = useT();
  if (totalDocs === 0) return null;
  const num = (n: number) => n.toLocaleString(intlLocale(lang));

  const first = (page - 1) * limit + 1;
  const last = Math.min(page * limit, totalDocs);

  const step = (delta: number) => onPage(Math.min(Math.max(1, page + delta), totalPages));

  const arrow = (dir: -1 | 1, enabled: boolean) => (
    <button
      className="btn btn-ghost btn-icon"
      onClick={() => step(dir)}
      disabled={!enabled || loading}
      title={dir === -1 ? t('pager.prev') : t('pager.next')}
      style={{ opacity: enabled ? 1 : 0.4 }}
    >
      {dir === -1 ? <CaretLeft /> : <CaretRight />}
    </button>
  );

  return (
    <div style={{ display: 'flex', alignItems: 'center', gap: 12, flexWrap: 'wrap', padding: '12px 4px 4px' }}>
      <span className="text-muted" style={{ fontSize: 12 }}>
        {t('pager.range', { first: num(first), last: num(last), total: num(totalDocs) })}
      </span>

      <div style={{ display: 'flex', alignItems: 'center', gap: 4, marginLeft: 'auto' }}>
        {arrow(-1, hasPrevPage)}
        <span className="text-muted" style={{ fontSize: 12, minWidth: 92, textAlign: 'center', fontVariantNumeric: 'tabular-nums' }}>
          {t('pager.page', { page, pages: totalPages })}
        </span>
        {arrow(1, hasNextPage)}
      </div>

      <select
        className="input"
        value={limit}
        onChange={(e) => onLimit(Number(e.target.value))}
        style={{ width: 'auto', minHeight: 32, fontSize: 12 }}
        title={t('pager.rowsPerPage')}
      >
        {PAGE_SIZES.map((n) => (
          <option key={n} value={n}>
            {t('pager.perPage', { n })}
          </option>
        ))}
      </select>
    </div>
  );
}
