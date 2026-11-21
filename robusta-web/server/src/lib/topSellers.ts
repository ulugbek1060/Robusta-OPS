import { MenuItem } from '../models/MenuItem.js';
import { Order } from '../models/Order.js';
import { itemsAt, menuScope } from './branchMenu.js';
import { daysBeforeNow } from './time.js';

/** What counts as a sale: every ticket that was not cancelled or left waiting. */
const SOLD = ['new', 'ready', 'completed'];

export const TOP_DAYS = 30;
export const MAX_TOP = 20;

export interface TopSeller<T> {
  item: T;
  /** Units sold in the window; 0 for an item the system picked to fill the list. */
  sold: number;
  /** `top`: earned its place by sales. `pick`: chosen by the system, as too little has sold yet. */
  reason: 'top' | 'pick';
}

/** A small seeded PRNG (mulberry32), so a day's picks are the same on every call. */
function seeded(seed: number) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function hash(s: string): number {
  let h = 2166136261;
  for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619);
  return h >>> 0;
}

/**
 * The best-selling orderable items of the last [days] — at one branch, or
 * across the chain without one — most units first. When fewer than [limit]
 * have sold, the rest are picked at random from what is on sale. The picks are
 * seeded by the day (and branch), so they hold still through the day instead
 * of reshuffling on every refresh.
 */
export async function topSellers(opts: { branchId?: string | null; limit: number; days?: number }) {
  const { branchId = null, limit, days = TOP_DAYS } = opts;

  const sales = await Order.aggregate<{ _id: string; units: number }>([
    { $match: { status: { $in: SOLD }, placedAt: { $gte: daysBeforeNow(days) }, ...(branchId ? { branchId } : {}) } },
    { $unwind: '$lines' },
    // Drinks only: shelf products have their own shop (docs/products.md).
    { $match: { 'lines.kind': { $ne: 'product' } } },
    { $group: { _id: '$lines.menuItemId', units: { $sum: '$lines.qty' } } },
    { $sort: { units: -1, _id: 1 } },
  ]);
  const unitsOf = new Map(sales.map((s) => [s._id, s.units]));

  // Only what can be ordered right now (and, at a branch, what it sells there).
  const onSale = (await itemsAt(branchId, await MenuItem.find({ available: true, archived: { $ne: true }, ...menuScope(branchId) }, { _id: 0 }).lean())).filter((i) => i.listed);

  const sold = onSale
    .filter((i) => (unitsOf.get(i.id) ?? 0) > 0)
    .sort((a, b) => unitsOf.get(b.id)! - unitsOf.get(a.id)! || a.name.localeCompare(b.name));

  const out: TopSeller<(typeof onSale)[number]>[] = sold.slice(0, limit).map((item) => ({ item, sold: unitsOf.get(item.id)!, reason: 'top' as const }));

  if (out.length < limit) {
    const rest = onSale.filter((i) => !unitsOf.has(i.id)).sort((a, b) => a.id.localeCompare(b.id));
    const rand = seeded(hash(`${new Date().toISOString().slice(0, 10)}|${branchId ?? 'chain'}`));
    // Fisher–Yates with the day's seed.
    for (let i = rest.length - 1; i > 0; i--) {
      const j = Math.floor(rand() * (i + 1));
      [rest[i], rest[j]] = [rest[j], rest[i]];
    }
    for (const item of rest.slice(0, limit - out.length)) out.push({ item, sold: 0, reason: 'pick' });
  }
  return out;
}

/** `?limit=` within 1…MAX_TOP, 8 by default. */
export function readLimit(v: unknown, fallback = 8): number {
  const n = Number(v);
  return Number.isInteger(n) && n >= 1 ? Math.min(n, MAX_TOP) : fallback;
}
