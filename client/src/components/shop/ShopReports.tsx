import { useEffect, useMemo, useState } from 'react';
import { DownloadSimple, Warning, ArrowUp, ArrowDown } from '@phosphor-icons/react';
import { useT } from '../../i18n/I18nContext';
import type { MsgKey } from '../../i18n/en';
import { errorMessage } from '../../lib/http';
import { shortSum, sum } from '../../lib/format';
import DateRangePicker, { useDateRange } from '../DateRangePicker';
import { PRODUCT_CATEGORIES, type GroupBy, type ReportQuery, type ShopStats, type TurnoverReport, type TurnoverRow } from '../../types/product';

/**
 * The shop's turnover and statistics by date (docs/shop-cost-and-reports.md).
 * The owner panel passes its branches (to pick one or see them all); the
 * branch panel shows its own branch only.
 */

type Branches = { id: string; name: string }[] | undefined;

const card: React.CSSProperties = { background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 20, boxShadow: 'var(--shadow-sm)' };
const nf = (n: number | null | undefined) => (n === null || n === undefined ? '—' : n.toLocaleString('ru-RU').replace(/\s/g, ' '));

function Filters({
  branches,
  branchId,
  setBranchId,
  category,
  setCategory,
  children,
}: {
  branches: Branches;
  branchId: string;
  setBranchId: (v: string) => void;
  category: string;
  setCategory: (v: string) => void;
  children?: React.ReactNode;
}) {
  const { t } = useT();
  return (
    <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
      {branches && (
        <select className="input" style={{ width: 'auto' }} value={branchId} onChange={(e) => setBranchId(e.target.value)}>
          <option value="">{t('moves.allBranches')}</option>
          {branches.map((b) => (
            <option key={b.id} value={b.id}>
              {b.name}
            </option>
          ))}
        </select>
      )}
      <select className="input" style={{ width: 'auto' }} value={category} onChange={(e) => setCategory(e.target.value)}>
        <option value="">{t('ownerMenu.allCategories')}</option>
        {PRODUCT_CATEGORIES.map((c) => (
          <option key={c} value={c}>
            {t(`pcat.${c}`)}
          </option>
        ))}
      </select>
      {children}
    </div>
  );
}

function useReport<T>(load: (q: ReportQuery) => Promise<T>, q: ReportQuery) {
  const { t } = useT();
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState('');
  const key = JSON.stringify(q);
  useEffect(() => {
    let live = true;
    setError('');
    load(q)
      .then((d) => live && setData(d))
      .catch((err) => live && setError(errorMessage(err, t('common.somethingWrong'))));
    return () => {
      live = false;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [load, key, t]);
  return { data, error };
}

/* — turnover — */

const GROUPS: GroupBy[] = ['variant', 'product', 'category', 'branch'];

export function TurnoverView({
  load,
  csvUrl,
  branches,
}: {
  load: (q: ReportQuery) => Promise<TurnoverReport>;
  csvUrl: (q: ReportQuery) => string;
  branches?: Branches;
}) {
  const { t } = useT();
  const [range, setRange] = useDateRange();
  const [branchId, setBranchId] = useState('');
  const [category, setCategory] = useState('');
  const [groupBy, setGroupBy] = useState<GroupBy>('variant');
  const q: ReportQuery = { ...range, branchId: branchId || undefined, category: category || undefined, groupBy };
  const { data, error } = useReport(load, q);

  const label = (r: TurnoverRow) =>
    groupBy === 'category' ? t(`pcat.${r.category}` as MsgKey) : groupBy === 'variant' ? `${r.name} · ${r.variant}` : (r.name ?? '');

  const cols: { key: keyof TurnoverRow; label: MsgKey; money?: boolean; pct?: boolean }[] = [
    { key: 'opening', label: 'turnover.opening' },
    { key: 'received', label: 'turnover.received' },
    { key: 'sold', label: 'turnover.sold' },
    { key: 'returned', label: 'turnover.returned' },
    { key: 'writtenOff', label: 'turnover.writtenOff' },
    { key: 'adjusted', label: 'turnover.adjusted' },
    { key: 'closing', label: 'turnover.closing' },
    { key: 'revenue', label: 'turnover.revenue', money: true },
    { key: 'cost', label: 'turnover.cost', money: true },
    { key: 'grossProfit', label: 'turnover.profit', money: true },
    { key: 'markupPct', label: 'turnover.markup', pct: true },
    { key: 'sellThroughPct', label: 'turnover.sellThrough', pct: true },
    { key: 'daysOfStock', label: 'turnover.daysOfStock' },
    { key: 'stockValue', label: 'turnover.stockValue', money: true },
  ];
  const cell = (r: TurnoverRow | TurnoverReport['totals'], c: (typeof cols)[number]) => {
    const v = r[c.key as keyof typeof r] as number | null;
    if (v === null || v === undefined) return '—';
    if (c.money) return sum(v);
    if (c.pct) return `${v}%`;
    if (c.key === 'adjusted' && v > 0) return `+${v}`;
    return nf(v);
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
      <DateRangePicker value={range} onChange={setRange} />
      <Filters branches={branches} branchId={branchId} setBranchId={setBranchId} category={category} setCategory={setCategory}>
        <select className="input" style={{ width: 'auto' }} value={groupBy} onChange={(e) => setGroupBy(e.target.value as GroupBy)} aria-label={t('turnover.groupBy')}>
          {GROUPS.filter((g) => g !== 'branch' || branches).map((g) => (
            <option key={g} value={g}>
              {t(`turnover.by.${g}`)}
            </option>
          ))}
        </select>
        <a className="btn btn-secondary" style={{ gap: 6, marginLeft: 'auto' }} href={csvUrl(q)}>
          <DownloadSimple /> {t('moves.csv')}
        </a>
      </Filters>

      {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}
      {!data && !error && <div className="text-muted" style={{ padding: '30px 0', textAlign: 'center' }}>{t('common.loading')}</div>}

      {data && data.warnings.length > 0 && (
        <div role="status" style={{ display: 'flex', gap: 8, padding: '10px 14px', borderRadius: 'var(--radius-md)', background: 'var(--color-accent-100)', fontSize: 13 }}>
          <Warning style={{ flexShrink: 0, marginTop: 2 }} />
          {t('turnover.mismatch', { n: data.warnings.length })}
        </div>
      )}
      {data && data.totals.unknownCostUnits > 0 && (
        <div className="text-muted" style={{ fontSize: 13 }}>
          {t('turnover.unknownCost', { n: data.totals.unknownCostUnits })}
        </div>
      )}

      {data && (
        <div className="ad-scroll" style={{ ...card, padding: 0 }}>
          <table className="table" style={{ minWidth: 1280 }}>
            <thead>
              <tr>
                <th>{t(`turnover.by.${groupBy}`)}</th>
                {cols.map((c) => (
                  <th key={c.key} style={{ textAlign: 'right', whiteSpace: 'nowrap' }}>
                    {t(c.label)}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {data.rows.map((r, i) => (
                <tr key={i}>
                  <td style={{ whiteSpace: 'nowrap' }}>{label(r)}</td>
                  {cols.map((c) => (
                    <td key={c.key} style={{ textAlign: 'right', whiteSpace: 'nowrap', fontVariantNumeric: 'tabular-nums' }}>
                      {cell(r, c)}
                    </td>
                  ))}
                </tr>
              ))}
              {data.rows.length === 0 && (
                <tr>
                  <td colSpan={cols.length + 1} className="text-muted" style={{ textAlign: 'center', padding: 28 }}>
                    {t('turnover.empty')}
                  </td>
                </tr>
              )}
            </tbody>
            {data.rows.length > 0 && (
              <tfoot>
                <tr style={{ fontFamily: 'var(--font-heading)' }}>
                  <td>{t('common.total')}</td>
                  {cols.map((c) => (
                    <td key={c.key} style={{ textAlign: 'right', whiteSpace: 'nowrap', fontVariantNumeric: 'tabular-nums', padding: '12px 14px' }}>
                      {cell(data.totals, c)}
                    </td>
                  ))}
                </tr>
              </tfoot>
            )}
          </table>
        </div>
      )}
      <div className="text-muted" style={{ fontSize: 12 }}>
        {t('turnover.hint')}
      </div>
    </div>
  );
}

/* — statistics — */

function Delta({ now, before, invert }: { now: number; before: number; invert?: boolean }) {
  const { t } = useT();
  if (!before) return <span className="text-muted" style={{ fontSize: 12 }}>{t('stats.noPrev')}</span>;
  const pct = Math.round(((now - before) / Math.abs(before)) * 100);
  const good = invert ? pct <= 0 : pct >= 0;
  return (
    <span style={{ fontSize: 12, display: 'inline-flex', alignItems: 'center', gap: 2, color: good ? 'var(--color-green-ink)' : 'var(--color-accent-300)' }}>
      {pct >= 0 ? <ArrowUp /> : <ArrowDown />}
      {Math.abs(pct)}% <span className="text-muted">{t('stats.vsPrev')}</span>
    </span>
  );
}

function Kpi({ label, value, sub, children }: { label: string; value: string; sub?: string; children?: React.ReactNode }) {
  return (
    <div style={{ ...card, padding: 16 }}>
      <div className="text-muted" style={{ fontSize: 12 }}>{label}</div>
      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 22, margin: '4px 0 2px', letterSpacing: '-0.02em' }}>{value}</div>
      {sub && <div className="text-muted" style={{ fontSize: 12 }}>{sub}</div>}
      {children}
    </div>
  );
}

/** Daily (or weekly) revenue as bars; hovering one shows its profit and units. */
function RevenueChart({ series, bucket }: { series: ShopStats['series']; bucket: ShopStats['bucket'] }) {
  const { t } = useT();
  const [hover, setHover] = useState<number | null>(null);
  const max = Math.max(1, ...series.map((s) => s.revenue));
  const W = 720;
  const Hh = 200;
  const slot = W / Math.max(1, series.length);
  const bw = Math.max(2, slot - 2); // a 2px gap between bars
  const h = hover === null ? null : series[hover];
  const ticks = series.length <= 1 ? [0] : [0, Math.floor((series.length - 1) / 2), series.length - 1];
  return (
    <div style={{ position: 'relative' }}>
      <svg viewBox={`0 0 ${W} ${Hh}`} preserveAspectRatio="none" style={{ width: '100%', height: Hh, display: 'block' }} onMouseLeave={() => setHover(null)}>
        {[0, 1, 2, 3].map((i) => (
          <line key={i} x1={0} y1={Hh - 1 - i * 63} x2={W} y2={Hh - 1 - i * 63} stroke="var(--color-neutral-800)" strokeWidth={1} />
        ))}
        {series.map((s, i) => {
          const bh = (s.revenue / max) * (Hh - 12);
          return (
            <g key={s.date} onMouseEnter={() => setHover(i)}>
              {/* The hit target is the whole column, taller than the bar. */}
              <rect x={i * slot} y={0} width={slot} height={Hh} fill="transparent" />
              {s.revenue > 0 && (
                <path
                  d={`M${i * slot + 1},${Hh} V${Hh - bh + Math.min(4, bh)} q0,-${Math.min(4, bh)} ${Math.min(4, bw / 2)},-${Math.min(4, bh)} H${i * slot + 1 + bw - Math.min(4, bw / 2)} q${Math.min(4, bw / 2)},0 ${Math.min(4, bw / 2)},${Math.min(4, bh)} V${Hh} Z`}
                  fill="var(--color-accent)"
                  opacity={hover === null || hover === i ? 1 : 0.45}
                />
              )}
            </g>
          );
        })}
      </svg>
      <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: 6 }}>
        {ticks.map((i) => (
          <span key={i} className="text-muted" style={{ fontSize: 11 }}>
            {series[i]?.date}
          </span>
        ))}
      </div>
      {h && (
        <div
          role="tooltip"
          style={{
            position: 'absolute',
            top: 0,
            left: `min(calc(${((hover! + 0.5) / series.length) * 100}% + 8px), calc(100% - 190px))`,
            background: 'var(--color-surface)',
            boxShadow: 'var(--shadow-lg)',
            borderRadius: 'var(--radius-md)',
            padding: '8px 10px',
            fontSize: 12,
            pointerEvents: 'none',
            width: 180,
          }}
        >
          <div style={{ fontFamily: 'var(--font-heading)', marginBottom: 2 }}>
            {bucket === 'week' ? t('stats.weekOf', { date: h.date }) : h.date}
          </div>
          <div>{t('turnover.revenue')}: {sum(h.revenue)}</div>
          <div>{t('turnover.profit')}: {sum(h.grossProfit)}</div>
          <div className="text-muted">{t('stats.units', { n: h.units })}</div>
        </div>
      )}
    </div>
  );
}

/** Rows as bars, sized by what the list is ranked by: money, or units sold. */
function BarList({
  rows,
  label,
  measure = 'revenue',
}: {
  rows: { revenue: number; grossProfit: number; units: number }[];
  label: (i: number) => string;
  measure?: 'revenue' | 'units' | 'grossProfit';
}) {
  const { t } = useT();
  const value = (r: (typeof rows)[number]) => r[measure];
  const max = Math.max(1, ...rows.map(value));
  if (rows.length === 0) return <div className="text-muted" style={{ fontSize: 13 }}>{t('analytics.noSales')}</div>;
  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
      {rows.map((r, i) => (
        <div key={i}>
          <div style={{ display: 'flex', justifyContent: 'space-between', gap: 12, fontSize: 13, marginBottom: 5 }}>
            <span>{label(i)}</span>
            <span className="text-muted">{measure === 'units' ? t('stats.units', { n: r.units }) : sum(r[measure])}</span>
          </div>
          <div style={{ height: 5, borderRadius: 3, background: 'var(--color-neutral-900)' }}>
            <div style={{ height: 5, borderRadius: 3, background: 'var(--color-accent)', width: `${Math.round((Math.max(0, value(r)) / max) * 100)}%` }} />
          </div>
          <div className="text-muted" style={{ fontSize: 11, marginTop: 4 }}>
            {measure === 'units'
              ? `${t('turnover.revenue')}: ${sum(r.revenue)} · ${t('turnover.profit')}: ${sum(r.grossProfit)}`
              : measure === 'grossProfit'
                ? `${t('turnover.revenue')}: ${sum(r.revenue)} · ${t('stats.units', { n: r.units })}`
                : `${t('turnover.profit')}: ${sum(r.grossProfit)} · ${t('stats.units', { n: r.units })}`}
          </div>
        </div>
      ))}
    </div>
  );
}

function ListCard({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <div style={card}>
      <h3 style={{ fontSize: 16, margin: '0 0 12px' }}>{title}</h3>
      {children}
    </div>
  );
}

export function StatsView({ load, branches }: { load: (q: ReportQuery) => Promise<ShopStats>; branches?: Branches }) {
  const { t } = useT();
  const [range, setRange] = useDateRange();
  const [branchId, setBranchId] = useState('');
  const [category, setCategory] = useState('');
  const q: ReportQuery = { ...range, branchId: branchId || undefined, category: category || undefined };
  const { data, error } = useReport(load, q);
  const k = data?.kpis;
  const p = data?.prevKpis;

  const empty = useMemo(() => !!data && data.kpis.units === 0 && data.kpis.writeOffValue === 0, [data]);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      <DateRangePicker value={range} onChange={setRange} />
      <Filters branches={branches} branchId={branchId} setBranchId={setBranchId} category={category} setCategory={setCategory} />
      {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}
      {!data && !error && <div className="text-muted" style={{ padding: '30px 0', textAlign: 'center' }}>{t('common.loading')}</div>}

      {data && k && p && (
        <>
          <div className="text-muted" style={{ fontSize: 12 }}>
            {t('stats.period', { from: data.from, to: data.to, pfrom: p.from, pto: p.to })}
          </div>
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(170px, 1fr))', gap: 12 }}>
            <Kpi label={t('turnover.revenue')} value={shortSum(k.revenue)}>
              <Delta now={k.revenue} before={p.revenue} />
            </Kpi>
            <Kpi label={t('turnover.profit')} value={shortSum(k.grossProfit)} sub={k.markupPct !== null ? t('stats.markup', { n: k.markupPct }) : undefined}>
              <Delta now={k.grossProfit} before={p.grossProfit} />
            </Kpi>
            <Kpi label={t('turnover.cost')} value={shortSum(k.cost)} />
            <Kpi label={t('stats.unitsSold')} value={nf(k.units)} sub={t('stats.tickets', { n: k.orders, avg: sum(k.avgTicket) })}>
              <Delta now={k.units} before={p.units} />
            </Kpi>
            <Kpi label={t('turnover.stockValue')} value={shortSum(k.stockValue)} sub={t('stats.stockUnits', { n: k.stockUnits })} />
            <Kpi label={t('stats.losses')} value={shortSum(k.writeOffValue + k.shortageValue)} sub={t('stats.lossesSub', { w: sum(k.writeOffValue), s: sum(k.shortageValue) })}>
              <Delta now={k.writeOffValue + k.shortageValue} before={p.writeOffValue + p.shortageValue} invert />
            </Kpi>
          </div>
          {(k.unknownCostUnits > 0 || k.stockUnitsWithoutCost > 0) && (
            <div className="text-muted" style={{ fontSize: 13 }}>
              {t('stats.unknownCost', { n: k.unknownCostUnits, m: k.stockUnitsWithoutCost })}
            </div>
          )}

          <div style={card}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 12, gap: 12, flexWrap: 'wrap' }}>
              <h3 style={{ fontSize: 16, margin: 0 }}>{data.bucket === 'week' ? t('stats.revenueWeekly') : t('stats.revenueDaily')}</h3>
              <span className="text-muted" style={{ fontSize: 12 }}>{t('analytics.total', { amount: sum(k.revenue) })}</span>
            </div>
            {empty ? <div className="text-muted" style={{ fontSize: 13 }}>{t('analytics.noSales')}</div> : <RevenueChart series={data.series} bucket={data.bucket} />}
          </div>

          <div className="ad-two">
            <ListCard title={t('stats.byCategory')}>
              <BarList rows={data.byCategory} label={(i) => t(`pcat.${data.byCategory[i].category}` as MsgKey)} />
            </ListCard>
            <ListCard title={t('stats.byChannel')}>
              <BarList rows={data.byChannel} label={(i) => t(`channel.${data.byChannel[i].channel}` as MsgKey)} />
            </ListCard>
          </div>
          {branches && !branchId && data.byBranch.length > 1 && (
            <ListCard title={t('stats.byBranch')}>
              <BarList rows={data.byBranch} label={(i) => data.byBranch[i].name} />
            </ListCard>
          )}

          <div className="ad-two">
            <ListCard title={t('stats.topSold')}>
              <BarList rows={data.topSold} measure="units" label={(i) => `${data.topSold[i].name} · ${data.topSold[i].variant}`} />
            </ListCard>
            <ListCard title={t('stats.topProfit')}>
              <BarList rows={data.topProfit} measure="grossProfit" label={(i) => `${data.topProfit[i].name} · ${data.topProfit[i].variant}`} />
            </ListCard>
          </div>

          <div className="ad-two">
            <ListCard title={t('stats.runningOut')}>
              <ShelfTable rows={data.runningOut} branches={!!branches && !branchId} empty={t('stats.runningOutNone')} />
            </ListCard>
            <ListCard title={t('stats.slowMovers')}>
              <ShelfTable rows={data.slowMovers} branches={!!branches && !branchId} empty={t('stats.slowNone')} />
            </ListCard>
          </div>

          {data.writeoffs.length > 0 && (
            <ListCard title={t('stats.writeoffs')}>
              <table className="table">
                <tbody>
                  {data.writeoffs.map((w) => (
                    <tr key={`${w.productId}~${w.variantId}`}>
                      <td>
                        {w.name} · {w.variant}
                        {w.notes.length > 0 && <div className="text-muted" style={{ fontSize: 12 }}>{w.notes.join(' · ')}</div>}
                      </td>
                      <td style={{ textAlign: 'right' }}>{t('stats.units', { n: w.units })}</td>
                      <td style={{ textAlign: 'right' }}>{sum(w.value)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </ListCard>
          )}
        </>
      )}
    </div>
  );
}

function ShelfTable({ rows, branches, empty }: { rows: ShopStats['slowMovers']; branches: boolean; empty: string }) {
  const { t } = useT();
  if (rows.length === 0) return <div className="text-muted" style={{ fontSize: 13 }}>{empty}</div>;
  return (
    <table className="table">
      <thead>
        <tr>
          <th>{t('stock.product')}</th>
          <th style={{ textAlign: 'right' }}>{t('shelf.onShelf')}</th>
          <th style={{ textAlign: 'right' }}>{t('turnover.sold')}</th>
          <th style={{ textAlign: 'right' }}>{t('turnover.daysOfStock')}</th>
        </tr>
      </thead>
      <tbody>
        {rows.map((r) => (
          <tr key={`${r.branchId}|${r.productId}|${r.variantId}`}>
            <td>
              {r.name} · {r.variant}
              {branches && <div className="text-muted" style={{ fontSize: 12 }}>{r.branch}</div>}
            </td>
            <td style={{ textAlign: 'right' }}>{r.qty}</td>
            <td style={{ textAlign: 'right' }}>{r.sold}</td>
            <td style={{ textAlign: 'right' }}>{r.daysOfStock ?? '—'}</td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}
