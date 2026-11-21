import { BranchMenuItem } from '../models/BranchMenuItem.js';
import { SIZE_IDS, SIZE_LABELS, appSizes, defaultSize, isSizeId, storedSizes, type SizeId, type StoredSize } from './sizes.js';

/**
 * A branch's own menu (docs/branches-plan.md). The chain menu is the catalogue;
 * a branch only stores what it does differently — an item it does not sell, a
 * size it does not pour, its own price — in BranchMenuItem. Everything that
 * prices an order resolves the item at its branch here first, so `chooseSize`,
 * `priceIn` and `defaultSize` then work unchanged.
 */

export interface BranchSize {
  id: SizeId;
  enabled: boolean;
  price: number | null;
}

export interface Override {
  listed: boolean;
  /** The branch's own on/off for a chain item (staff); `listed` is the owner's. */
  available: boolean;
  price: number | null;
  sizes: BranchSize[];
}

interface Sellable {
  id: string;
  /** The branch that owns the item; null/absent = a chain item. */
  branchId?: string | null;
  price: number;
  sizes?: unknown;
}

export function asOverride(raw: unknown): Override | null {
  if (!raw) return null;
  const o = raw as Partial<Override>;
  return {
    listed: o.listed !== false,
    available: o.available !== false,
    price: typeof o.price === 'number' && o.price > 0 ? o.price : null,
    sizes: (Array.isArray(o.sizes) ? o.sizes : [])
      .filter((s) => isSizeId(s?.id))
      .map((s) => ({ id: s.id, enabled: s.enabled !== false, price: typeof s.price === 'number' && s.price > 0 ? s.price : null })),
  };
}

/** The branch's overrides by menu item id; all of them, or only for [ids]. */
export async function loadOverrides(branchId: string, ids?: string[]): Promise<Map<string, Override>> {
  const docs = await BranchMenuItem.find({ branchId, ...(ids ? { menuItemId: { $in: ids } } : {}) }, { _id: 0 }).lean();
  return new Map(docs.map((d) => [d.menuItemId, asOverride(d)!]));
}

/** The sizes as sold at the branch: a size is on when the chain and the branch both have it on. */
function sizesAt(item: Sellable, ov: Override | null): StoredSize[] {
  return storedSizes(item).map((s) => {
    const mine = ov?.sizes.find((x) => x.id === s.id);
    return { ...s, enabled: s.enabled && (mine?.enabled ?? true), price: mine?.price ?? s.price };
  });
}

/**
 * The item as the branch sells it: `listed` (does the branch sell it at all),
 * and `price`/`sizes` at the branch's prices. With sizes, `price` is the
 * branch's default size, as on the chain item.
 */
export function resolveItem<T extends Sellable>(item: T, ov: Override | null): T & { listed: boolean } {
  if (!ov) return { ...item, listed: true };
  const sizes = sizesAt(item, ov);
  const chainHasSizes = defaultSize(item) !== null;
  const def = defaultSize({ sizes });
  // A sized item whose every size is off here is not sold here either.
  const listed = ov.listed && ov.available && (!chainHasSizes || def !== null);
  const price = chainHasSizes ? (def?.price ?? item.price) : (ov.price ?? item.price);
  return { ...item, sizes, price, listed };
}

/** The item belongs to another branch: never sold at [branchId] (or chain-wide). */
export function foreignTo(item: { branchId?: string | null }, branchId: string | null | undefined): boolean {
  return !!item.branchId && item.branchId !== branchId;
}

/**
 * The Mongo filter for what a branch may sell: chain items plus its own. With
 * no branch, chain items only. (`branchId: null` also matches a missing field.)
 */
export function menuScope(branchId: string | null | undefined) {
  return branchId ? { branchId: { $in: [null, branchId] } } : { branchId: null };
}

/**
 * [items] as sold at [branchId]; with no branch, as the chain sells them.
 * Another branch's own item is never `listed`, so carts and orders drop it.
 */
export async function itemsAt<T extends Sellable>(branchId: string | null | undefined, items: T[]): Promise<(T & { listed: boolean })[]> {
  if (!branchId || items.length === 0) return items.map((i) => ({ ...i, listed: !foreignTo(i, branchId) }));
  const overrides = await loadOverrides(branchId, items.map((i) => i.id));
  return items.map((i) => {
    const r = resolveItem(i, overrides.get(i.id) ?? null);
    return foreignTo(i, branchId) ? { ...r, listed: false } : r;
  });
}

/** What the branch panel shows beside a chain item: how this branch sells it. */
export function atBranchView(item: Sellable, ov: Override | null) {
  const r = resolveItem(item, ov);
  return { listed: r.listed, available: ov?.available !== false, price: r.price, sizes: r.sizes, overridden: ov !== null };
}

/**
 * One row of the owner's "Menu & prices" page for a branch: the chain values
 * next to the branch's own, and what a customer pays here.
 */
export function branchMenuRow<T extends Sellable & { name: string; category?: string; imageUrl?: string; available?: boolean; archived?: boolean | null }>(
  item: T,
  ov: Override | null
) {
  const resolved = resolveItem(item, ov);
  const chain = storedSizes(item);
  return {
    id: item.id,
    name: item.name,
    category: item.category,
    imageUrl: item.imageUrl ?? '',
    // Sold chain-wide at all (the chain switch the owner has on the main menu).
    available: item.available !== false && !item.archived,
    listed: ov?.listed !== false,
    // The branch staff's own switch ("sold out here").
    branchAvailable: ov?.available !== false,
    chainPrice: item.price,
    price: ov?.price ?? null,
    sizes: chain.map((s) => {
      const mine = ov?.sizes.find((x) => x.id === s.id);
      return {
        id: s.id,
        label: SIZE_LABELS[s.id],
        chainEnabled: s.enabled,
        chainPrice: s.price,
        enabled: mine?.enabled ?? true,
        price: mine?.price ?? null,
      };
    }),
    // What a customer at this branch sees.
    effective: { listed: resolved.listed, price: resolved.price, sizes: appSizes(resolved) },
    overridden: ov !== null,
  };
}

/** True when [ov] changes nothing — such an override is deleted, not stored. */
export function isPlain(ov: Override): boolean {
  return ov.listed && ov.available && ov.price === null && ov.sizes.every((s) => s.enabled && s.price === null);
}

function readPrice(v: unknown): { ok: true; value: number | null } | { ok: false } {
  if (v === null || v === '') return { ok: true, value: null };
  const n = Number(v);
  if (!Number.isFinite(n) || n <= 0) return { ok: false };
  return { ok: true, value: Math.round(n) };
}

const PRICE_ERROR = 'A branch price must be greater than zero, or empty for the chain price.';

/**
 * Applies the owner's patch `{ listed?, price?, sizes?: [{ id, enabled?, price? }] }`
 * to the current override. Only fields sent are changed; a `null` price returns
 * to the chain price.
 */
export function patchOverride(current: Override | null, body: Record<string, unknown>): { ok: true; value: Override } | { ok: false; error: string } {
  const next: Override = current
    ? { ...current, sizes: current.sizes.map((s) => ({ ...s })) }
    : { listed: true, available: true, price: null, sizes: [] };

  if ('listed' in body) {
    if (typeof body.listed !== 'boolean') return { ok: false, error: 'listed must be true or false.' };
    next.listed = body.listed;
  }
  if ('available' in body) {
    if (typeof body.available !== 'boolean') return { ok: false, error: 'available must be true or false.' };
    next.available = body.available;
  }
  if ('price' in body) {
    const p = readPrice(body.price);
    if (!p.ok) return { ok: false, error: PRICE_ERROR };
    next.price = p.value;
  }
  if ('sizes' in body) {
    if (!Array.isArray(body.sizes)) return { ok: false, error: 'sizes must be a list of { id, enabled, price }.' };
    for (const raw of body.sizes) {
      const row = (raw ?? {}) as Record<string, unknown>;
      if (!isSizeId(row.id)) return { ok: false, error: 'Size must be one of S, M, L.' };
      let size = next.sizes.find((s) => s.id === row.id);
      if (!size) {
        size = { id: row.id, enabled: true, price: null };
        next.sizes.push(size);
      }
      if ('enabled' in row) {
        if (typeof row.enabled !== 'boolean') return { ok: false, error: 'enabled must be true or false.' };
        size.enabled = row.enabled;
      }
      if ('price' in row) {
        const p = readPrice(row.price);
        if (!p.ok) return { ok: false, error: PRICE_ERROR };
        size.price = p.value;
      }
    }
  }
  next.sizes = SIZE_IDS.map((id) => next.sizes.find((s) => s.id === id)).filter((s): s is BranchSize => !!s && (!s.enabled || s.price !== null));
  return { ok: true, value: next };
}

/** Stores [ov] for the branch and item, or deletes it when it changes nothing. */
export async function saveOverride(branchId: string, menuItemId: string, ov: Override): Promise<Override | null> {
  if (isPlain(ov)) {
    await BranchMenuItem.deleteOne({ branchId, menuItemId });
    return null;
  }
  await BranchMenuItem.updateOne(
    { branchId, menuItemId },
    { $set: { listed: ov.listed, available: ov.available, price: ov.price, sizes: ov.sizes, updatedAt: new Date() } },
    { upsert: true }
  );
  return ov;
}
