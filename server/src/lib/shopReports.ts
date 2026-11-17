import { BranchStock } from '../models/BranchStock.js';
import { Branch } from '../models/Branch.js';
import { Product } from '../models/Product.js';
import { StockMove } from '../models/StockMove.js';
import { PICKUP } from '../config/orders.js';
import { DAY_MS } from './time.js';
import { stockKey } from './stock.js';

/**
 * The shop's reports (docs/shop-cost-and-reports.md): turnover and statistics
 * over a date range. Everything is read from StockMove — every change to a
 * shelf, with sales carrying their price and cost — so any past day's stock
 * can be rebuilt and nothing has to be kept in step.
 *
 * Days are the branch's days (UTC+5): a sale at 23:59 belongs to that day.
 */

const OFFSET_MS = PICKUP.branchUtcOffsetMinutes * 60 * 1000;
export const MAX_DAYS = 366;

export interface Range {
  from: Date;
  /** Exclusive: the start of the day after `to`. */
  until: Date;
  days: number;
  fromDay: string;
  toDay: string;
}

/** `YYYY-MM-DD` at the branch → the moment its day starts. */
function dayStart(day: string): Date | null {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(day);
  if (!m) return null;
  const t = Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])) - OFFSET_MS;
  return Number.isNaN(t) ? null : new Date(t);
}

/** The branch's calendar day of a moment, as `YYYY-MM-DD`. */
export function localDay(d: Date): string {
  return new Date(d.getTime() + OFFSET_MS).toISOString().slice(0, 10);
}

/**
 * `?from=&to=` (inclusive days at the branch). Left out: the last 30 days up
 * to today. Refused when unreadable, reversed or longer than MAX_DAYS.
 */
export function readRange(q: { from?: unknown; to?: unknown }): Range | { error: string } {
  const today = localDay(new Date());
  const toDay = typeof q.to === 'string' && q.to ? q.to : today;
  const until0 = dayStart(toDay);
  if (!until0) return { error: 'Choose the start and end dates.' };
  const fromDay = typeof q.from === 'string' && q.from ? q.from : localDay(new Date(until0.getTime() - 29 * DAY_MS));
  const from = dayStart(fromDay);
  if (!from || from > until0) return { error: 'Choose the start and end dates.' };
  const until = new Date(until0.getTime() + DAY_MS);
  const days = Math.round((until.getTime() - from.getTime()) / DAY_MS);
  if (days > MAX_DAYS) return { error: 'Choose a period of at most 366 days.' };
  return { from, until, days, fromDay, toDay };
}

/** The same number of days just before [r], for "compared with the previous period". */
export function previousRange(r: Range): Range {
  const from = new Date(r.from.getTime() - r.days * DAY_MS);
  return { from, until: r.from, days: r.days, fromDay: localDay(from), toDay: localDay(new Date(r.from.getTime() - 1)) };
}

export interface Scope {
  branchId?: string | null;
  productId?: string | null;
  category?: string | null;
}

/** The StockMove / BranchStock filter for a scope. Category becomes a list of product ids. */
async function scopeFilter(scope: Scope): Promise<Record<string, unknown>> {
  const f: Record<string, unknown> = {};
  if (scope.branchId) f.branchId = scope.branchId;
  if (scope.productId) f.productId = scope.productId;
  else if (scope.category) f.productId = { $in: (await Product.find({ category: scope.category }, { id: 1 }).lean()).map((p) => p.id) };
  return f;
}

type Move = {
  branchId: string;
  productId: string;
  variantId: string;
  productName?: string;
  variantLabel?: string;
  reason: string;
  delta: number;
  unitCost?: number | null;
  costTotal?: number | null;
  unitPrice?: number | null;
  channel?: string | null;
  orderId?: string | null;
  note?: string;
  at: Date;
};

async function movesIn(range: { from: Date; until: Date }, filter: Record<string, unknown>): Promise<Move[]> {
  return StockMove.find(
    { ...filter, at: { $gte: range.from, $lt: range.until } },
    { _id: 0, branchId: 1, productId: 1, variantId: 1, productName: 1, variantLabel: 1, reason: 1, delta: 1, unitCost: 1, costTotal: 1, unitPrice: 1, channel: 1, orderId: 1, note: 1, at: 1 }
  ).lean<Move[]>();
}

/** Money a sale or a return brought: a sale's delta is negative, a return's positive. */
const revenueOf = (m: Move) => (m.reason === 'sale' || m.reason === 'return' ? -m.delta * (m.unitPrice ?? 0) : 0);
/** What it cost: positive for a sale, negative for a return; 0 when the cost is not known. */
const cogsOf = (m: Move) => (m.reason === 'sale' || m.reason === 'return' ? -(m.costTotal ?? 0) : 0);
const costKnown = (m: Move) => typeof m.unitCost === 'number';

/** Names, labels and categories for display, by `productId~variantId`. */
async function catalogue(): Promise<{ names: Map<string, { name: string; variant: string; category: string }>; categories: Map<string, string> }> {
  const products = await Product.find({}, { _id: 0, id: 1, name: 1, category: 1, variants: 1 }).lean();
  const names = new Map<string, { name: string; variant: string; category: string }>();
  const categories = new Map<string, string>();
  for (const p of products) {
    categories.set(p.id, p.category);
    for (const v of p.variants) names.set(stockKey(p.id, v.id), { name: p.name, variant: v.label, category: p.category });
  }
  return { names, categories };
}

/* — turnover — */

export const GROUP_BY = ['variant', 'product', 'category', 'branch'] as const;
export type GroupBy = (typeof GROUP_BY)[number];

interface Acc {
  opening: number;
  received: number;
  sold: number;
  returned: number;
  writtenOff: number;
  adjusted: number;
  closing: number;
  revenue: number;
  cost: number;
  knownRevenue: number;
  unknownCostUnits: number;
  receivedCost: number;
  writeOffCost: number;
  stockValue: number | null;
}

const emptyAcc = (): Acc => ({
  opening: 0,
  received: 0,
  sold: 0,
  returned: 0,
  writtenOff: 0,
  adjusted: 0,
  closing: 0,
  revenue: 0,
  cost: 0,
  knownRevenue: 0,
  unknownCostUnits: 0,
  receivedCost: 0,
  writeOffCost: 0,
  stockValue: 0,
});

function addInto(into: Acc, a: Acc) {
  for (const k of Object.keys(a) as (keyof Acc)[]) {
    if (k === 'stockValue') into.stockValue = into.stockValue === null || a.stockValue === null ? null : into.stockValue + a.stockValue;
    else into[k] += a[k];
  }
}

/** The ratios and estimates every row carries, from its sums. */
function derive(a: Acc, days: number) {
  const profit = a.knownRevenue - a.cost;
  const netSold = a.sold - a.returned;
  const perDay = netSold / days;
  const round1 = (n: number) => Math.round(n * 10) / 10;
  return {
    ...a,
    grossProfit: profit,
    // Markup on cost, as the owner thinks of it: (price − cost) / cost.
    markupPct: a.cost > 0 ? round1((profit / a.cost) * 100) : null,
    sellThroughPct: a.opening + a.received > 0 ? round1((netSold / (a.opening + a.received)) * 100) : null,
    daysOfStock: perDay > 0 ? Math.round(a.closing / perDay) : null,
  };
}

export async function turnover(range: Range, scope: Scope, groupBy: GroupBy) {
  const filter = await scopeFilter(scope);
  const [opening, moves, stock, { names }, branches] = await Promise.all([
    StockMove.aggregate<{ _id: { b: string; p: string; v: string }; qty: number }>([
      { $match: { ...filter, at: { $lt: range.from } } },
      { $group: { _id: { b: '$branchId', p: '$productId', v: '$variantId' }, qty: { $sum: '$delta' } } },
    ]),
    movesIn(range, filter),
    BranchStock.find(filter, { _id: 0, branchId: 1, productId: 1, variantId: 1, qty: 1, avgCost: 1 }).lean(),
    catalogue(),
    Branch.find({}, { _id: 0, id: 1, name: 1 }).lean(),
  ]);

  // The finest grain first: one row per branch × variant.
  const fine = new Map<string, Acc & { b: string; p: string; v: string; label?: { name: string; variant: string } }>();
  const row = (b: string, p: string, v: string) => {
    const k = `${b}|${p}|${v}`;
    let r = fine.get(k);
    if (!r) fine.set(k, (r = { ...emptyAcc(), b, p, v }));
    return r;
  };
  for (const o of opening) row(o._id.b, o._id.p, o._id.v).opening = o.qty;
  for (const m of moves) {
    const r = row(m.branchId, m.productId, m.variantId);
    if (!r.label && m.productName) r.label = { name: m.productName, variant: m.variantLabel ?? '' };
    if (m.reason === 'receive') {
      r.received += m.delta;
      r.receivedCost += m.costTotal ?? 0;
    } else if (m.reason === 'sale') r.sold += -m.delta;
    else if (m.reason === 'return') r.returned += m.delta;
    else if (m.reason === 'writeoff') {
      r.writtenOff += -m.delta;
      r.writeOffCost += -(m.costTotal ?? 0);
    } else if (m.reason === 'adjust') r.adjusted += m.delta;
    r.revenue += revenueOf(m);
    if (m.reason === 'sale' || m.reason === 'return') {
      if (costKnown(m)) {
        r.cost += cogsOf(m);
        r.knownRevenue += revenueOf(m);
      } else r.unknownCostUnits += -m.delta;
    }
  }
  const costByKey = new Map(stock.map((s) => [`${s.branchId}|${s.productId}|${s.variantId}`, s]));
  const warnings: { branchId: string; productId: string; variantId: string; expected: number; actual: number }[] = [];
  const endsToday = range.until.getTime() > Date.now();
  for (const [k, r] of fine) {
    r.closing = r.opening + r.received - r.sold + r.returned - r.writtenOff + r.adjusted;
    const s = costByKey.get(k);
    r.stockValue = s?.avgCost != null ? r.closing * s.avgCost : r.closing === 0 ? 0 : null;
    // Up to today, the rebuilt count must match the shelf; a gap means a count changed without a move.
    if (endsToday && (s?.qty ?? 0) !== r.closing) warnings.push({ branchId: r.b, productId: r.p, variantId: r.v, expected: r.closing, actual: s?.qty ?? 0 });
  }

  const branchName = new Map(branches.map((b) => [b.id, b.name]));
  const grouped = new Map<string, Acc & { key: Record<string, string> }>();
  for (const r of fine.values()) {
    const meta = names.get(stockKey(r.p, r.v)) ?? { name: r.label?.name ?? r.p, variant: r.label?.variant ?? r.v, category: '' };
    const key: Record<string, string> =
      groupBy === 'variant'
        ? { productId: r.p, variantId: r.v, name: meta.name, variant: meta.variant, category: meta.category }
        : groupBy === 'product'
          ? { productId: r.p, name: meta.name, category: meta.category }
          : groupBy === 'category'
            ? { category: meta.category || 'other' }
            : { branchId: r.b, name: branchName.get(r.b) ?? r.b };
    const id = Object.values(key).slice(0, 2).join('|');
    let g = grouped.get(id);
    if (!g) grouped.set(id, (g = { ...emptyAcc(), key }));
    addInto(g, r);
  }

  const totals = emptyAcc();
  for (const g of grouped.values()) addInto(totals, g);
  const rows = [...grouped.values()]
    .map(({ key, ...acc }) => ({ ...(key as { name?: string; category?: string }), ...key, ...derive(acc, range.days) }))
    .sort((a, b) => b.revenue - a.revenue || String(a.name ?? a.category).localeCompare(String(b.name ?? b.category)));

  return { from: range.fromDay, to: range.toDay, days: range.days, groupBy, rows, totals: derive(totals, range.days), warnings };
}

/* — statistics — */

function kpisOf(moves: Move[]) {
  let revenue = 0;
  let cost = 0;
  let knownRevenue = 0;
  let units = 0;
  let unknownCostUnits = 0;
  let writeOffValue = 0;
  let shortageValue = 0;
  // Tickets: a sale with no ticket counts as its own; a ticket cancelled and
  // given back nets to nothing and is not counted.
  const tickets = new Map<string, { units: number; revenue: number }>();
  for (const [i, m] of moves.entries()) {
    if (m.reason === 'sale' || m.reason === 'return') {
      revenue += revenueOf(m);
      units += -m.delta;
      if (costKnown(m)) {
        cost += cogsOf(m);
        knownRevenue += revenueOf(m);
      } else unknownCostUnits += -m.delta;
      const key = m.orderId ?? `move:${i}`;
      const t = tickets.get(key) ?? { units: 0, revenue: 0 };
      t.units += -m.delta;
      t.revenue += revenueOf(m);
      tickets.set(key, t);
    } else if (m.reason === 'writeoff') writeOffValue += -(m.costTotal ?? 0);
    else if (m.reason === 'adjust' && m.delta < 0) shortageValue += -(m.costTotal ?? 0);
  }
  const profit = knownRevenue - cost;
  const sold = [...tickets.values()].filter((t) => t.units > 0);
  return {
    revenue,
    cost,
    grossProfit: profit,
    markupPct: cost > 0 ? Math.round((profit / cost) * 1000) / 10 : null,
    units,
    orders: sold.length,
    avgTicket: sold.length ? Math.round(sold.reduce((a, t) => a + t.revenue, 0) / sold.length) : 0,
    writeOffValue,
    shortageValue,
    unknownCostUnits,
  };
}

export async function stats(range: Range, scope: Scope) {
  const filter = await scopeFilter(scope);
  const prev = previousRange(range);
  const [moves, prevMoves, stock, { names, categories }, branches] = await Promise.all([
    movesIn(range, filter),
    movesIn(prev, filter),
    BranchStock.find(filter, { _id: 0, branchId: 1, productId: 1, variantId: 1, qty: 1, avgCost: 1 }).lean(),
    catalogue(),
    Branch.find({}, { _id: 0, id: 1, name: 1 }).lean(),
  ]);
  const sales = moves.filter((m) => m.reason === 'sale' || m.reason === 'return');

  // Daily buckets; weekly once the period is longer than about two months.
  const weekly = range.days > 62;
  const bucketOf = (d: Date) => {
    const day = localDay(d);
    if (!weekly) return day;
    const idx = Math.floor((dayStart(day)!.getTime() - range.from.getTime()) / (7 * DAY_MS));
    return localDay(new Date(range.from.getTime() + idx * 7 * DAY_MS));
  };
  const series = new Map<string, { date: string; revenue: number; cost: number; grossProfit: number; units: number }>();
  for (let t = range.from.getTime(); t < range.until.getTime(); t += (weekly ? 7 : 1) * DAY_MS) {
    const date = localDay(new Date(t));
    series.set(date, { date, revenue: 0, cost: 0, grossProfit: 0, units: 0 });
  }
  const sumBy = (key: (m: Move) => string) => {
    const out = new Map<string, { revenue: number; cost: number; grossProfit: number; units: number }>();
    for (const m of sales) {
      const k = key(m);
      const s = out.get(k) ?? { revenue: 0, cost: 0, grossProfit: 0, units: 0 };
      s.revenue += revenueOf(m);
      s.units += -m.delta;
      if (costKnown(m)) {
        s.cost += cogsOf(m);
        s.grossProfit += revenueOf(m) - cogsOf(m);
      }
      out.set(k, s);
    }
    return out;
  };
  for (const [date, s] of sumBy((m) => bucketOf(m.at))) {
    const b = series.get(date);
    if (b) Object.assign(b, s);
  }

  const asList = (m: Map<string, { revenue: number; cost: number; grossProfit: number; units: number }>, label: (k: string) => Record<string, string>) =>
    [...m.entries()].map(([k, v]) => ({ ...label(k), ...v })).sort((a, b) => b.revenue - a.revenue);
  const branchName = new Map(branches.map((b) => [b.id, b.name]));
  const variantLabel = (k: string) => {
    const [p, v] = k.split('~');
    const n = names.get(k);
    return { productId: p, variantId: v, name: n?.name ?? p, variant: n?.variant ?? v };
  };

  const byVariant = asList(
    sumBy((m) => stockKey(m.productId, m.variantId)),
    variantLabel
  );

  // Pace of sale per branch × variant over the period, for "days of stock".
  const soldAt = new Map<string, number>();
  for (const m of sales) soldAt.set(`${m.branchId}|${stockKey(m.productId, m.variantId)}`, (soldAt.get(`${m.branchId}|${stockKey(m.productId, m.variantId)}`) ?? 0) + -m.delta);
  const shelves = stock.map((s) => {
    const sold = soldAt.get(`${s.branchId}|${stockKey(s.productId, s.variantId)}`) ?? 0;
    const perDay = sold / range.days;
    return {
      branchId: s.branchId,
      branch: branchName.get(s.branchId) ?? s.branchId,
      ...variantLabel(stockKey(s.productId, s.variantId)),
      qty: s.qty,
      sold,
      daysOfStock: perDay > 0 ? Math.round(s.qty / perDay) : null,
      stockValue: s.avgCost != null ? s.qty * s.avgCost : null,
    };
  });

  const writeoffs = new Map<string, { units: number; value: number; notes: string[] }>();
  for (const m of moves.filter((x) => x.reason === 'writeoff')) {
    const k = stockKey(m.productId, m.variantId);
    const w = writeoffs.get(k) ?? { units: 0, value: 0, notes: [] };
    w.units += -m.delta;
    w.value += -(m.costTotal ?? 0);
    if (m.note && w.notes.length < 3 && !w.notes.includes(m.note)) w.notes.push(m.note);
    writeoffs.set(k, w);
  }

  return {
    from: range.fromDay,
    to: range.toDay,
    days: range.days,
    bucket: weekly ? 'week' : 'day',
    kpis: {
      ...kpisOf(moves),
      stockValue: stock.reduce((a, s) => a + (s.avgCost != null ? s.qty * s.avgCost : 0), 0),
      stockUnits: stock.reduce((a, s) => a + s.qty, 0),
      stockUnitsWithoutCost: stock.reduce((a, s) => a + (s.avgCost == null ? s.qty : 0), 0),
    },
    prevKpis: { from: prev.fromDay, to: prev.toDay, ...kpisOf(prevMoves) },
    series: [...series.values()],
    byCategory: asList(
      sumBy((m) => categories.get(m.productId) ?? 'other'),
      (k) => ({ category: k })
    ),
    byChannel: asList(
      sumBy((m) => m.channel ?? 'counter'),
      (k) => ({ channel: k })
    ),
    byBranch: asList(
      sumBy((m) => m.branchId),
      (k) => ({ branchId: k, name: branchName.get(k) ?? k })
    ),
    topSold: [...byVariant].sort((a, b) => b.units - a.units).slice(0, 10),
    topProfit: [...byVariant].sort((a, b) => b.grossProfit - a.grossProfit).slice(0, 10),
    // Money sitting on a shelf: stock that did not sell, or would take two months to.
    slowMovers: shelves
      .filter((s) => s.qty > 0 && (s.sold === 0 || (s.daysOfStock ?? 0) > 60))
      .sort((a, b) => (b.stockValue ?? 0) - (a.stockValue ?? 0) || b.qty - a.qty)
      .slice(0, 15),
    // Selling, and gone within a week at this pace.
    runningOut: shelves
      .filter((s) => s.sold > 0 && s.daysOfStock !== null && s.daysOfStock < 7)
      .sort((a, b) => (a.daysOfStock ?? 0) - (b.daysOfStock ?? 0))
      .slice(0, 15),
    writeoffs: [...writeoffs.entries()].map(([k, w]) => ({ ...variantLabel(k), ...w })).sort((a, b) => b.value - a.value || b.units - a.units),
  };
}

/** A turnover report as CSV (UTF-8 with BOM, so Excel reads Cyrillic and Uzbek letters). */
export function turnoverCsv(report: Awaited<ReturnType<typeof turnover>>): string {
  const cols = [
    'name',
    'variant',
    'category',
    'opening',
    'received',
    'sold',
    'returned',
    'writtenOff',
    'adjusted',
    'closing',
    'revenue',
    'cost',
    'grossProfit',
    'markupPct',
    'sellThroughPct',
    'daysOfStock',
    'stockValue',
    'unknownCostUnits',
  ];
  const cell = (v: unknown) => `"${String(v ?? '').replace(/"/g, '""')}"`;
  const rows = report.rows.map((r) => cols.map((c) => cell((r as Record<string, unknown>)[c])).join(','));
  const total = cols.map((c, i) => cell(i === 0 ? 'TOTAL' : (report.totals as Record<string, unknown>)[c])).join(',');
  return `﻿${[cols.join(','), ...rows, total].join('\n')}`;
}
