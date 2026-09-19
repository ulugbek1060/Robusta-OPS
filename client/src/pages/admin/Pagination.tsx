import { CaretLeft, CaretRight } from '@phosphor-icons/react';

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
  noun = 'rows',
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
  noun?: string;
}) {
  if (totalDocs === 0) return null;

  const first = (page - 1) * limit + 1;
  const last = Math.min(page * limit, totalDocs);

  const step = (delta: number) => onPage(Math.min(Math.max(1, page + delta), totalPages));

  const arrow = (dir: -1 | 1, enabled: boolean) => (
    <button
      className="btn btn-ghost btn-icon"
      onClick={() => step(dir)}
      disabled={!enabled || loading}
      title={dir === -1 ? 'Previous page' : 'Next page'}
      style={{ opacity: enabled ? 1 : 0.4 }}
    >
      {dir === -1 ? <CaretLeft /> : <CaretRight />}
    </button>
  );

  return (
    <div style={{ display: 'flex', alignItems: 'center', gap: 12, flexWrap: 'wrap', padding: '12px 4px 4px' }}>
      <span className="text-muted" style={{ fontSize: 12 }}>
        {first.toLocaleString('en-US')}–{last.toLocaleString('en-US')} of {totalDocs.toLocaleString('en-US')} {noun}
      </span>

      <div style={{ display: 'flex', alignItems: 'center', gap: 4, marginLeft: 'auto' }}>
        {arrow(-1, hasPrevPage)}
        <span className="text-muted" style={{ fontSize: 12, minWidth: 92, textAlign: 'center', fontVariantNumeric: 'tabular-nums' }}>
          Page {page} of {totalPages}
        </span>
        {arrow(1, hasNextPage)}
      </div>

      <select
        className="input"
        value={limit}
        onChange={(e) => onLimit(Number(e.target.value))}
        style={{ width: 'auto', minHeight: 32, fontSize: 12 }}
        title="Rows per page"
      >
        {PAGE_SIZES.map((n) => (
          <option key={n} value={n}>
            {n} per page
          </option>
        ))}
      </select>
    </div>
  );
}
