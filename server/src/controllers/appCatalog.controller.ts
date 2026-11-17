import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';
import { MENU_CATEGORIES, MenuItem } from '../models/MenuItem.js';
import { andFilters, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';
import { oneOf } from '../lib/parse.js';
import { appSizes } from '../lib/sizes.js';
import { itemsAt, loadOverrides, menuScope, resolveItem } from '../lib/branchMenu.js';
import { readLimit, topSellers } from '../lib/topSellers.js';
import { APP_VISIBLE_BRANCH } from '../lib/branchVisibility.js';

// What the app may see of a menu item. `available` and `archived` are absent on
// purpose: everything served here is orderable, so they would always be the
// same value.
const ITEM_FIELDS = {
  _id: 0,
  id: 1,
  name: 1,
  category: 1,
  price: 1,
  sizes: 1,
  description: 1,
  roast: 1,
  origin: 1,
  caffeineMg: 1,
  calories: 1,
  prepMinutes: 1,
  ingredients: 1,
  imageUrl: 1,
};

/** An item as the app reads it: only the sizes that are switched on, labelled. */
function appItem<T extends { sizes?: unknown }>(item: T) {
  return { ...item, sizes: appSizes(item) };
}

/** Only what can be ordered right now. */
const ORDERABLE = { available: true, archived: { $ne: true } };

const BRANCH_FIELDS = {
  _id: 0,
  id: 1,
  name: 1,
  address: 1,
  phone: 1,
  lat: 1,
  lng: 1,
  opensAt: 1,
  closesAt: 1,
  isOpen: 1,
  logoUrl: 1,
  coverUrl: 1,
  bio: 1,
};

export async function listBranches(_req: Request, res: Response) {
  const branches = await Branch.find(APP_VISIBLE_BRANCH, BRANCH_FIELDS).sort({ name: 1, id: 1 }).lean();
  res.json({ docs: branches });
}

/** One branch with its profile — the app's branch page. */
export async function getBranch(req: Request, res: Response) {
  const branch = await Branch.findOne({ id: req.params.id, ...APP_VISIBLE_BRANCH }, BRANCH_FIELDS).lean();
  if (!branch) {
    res.status(404).json({ error: 'Branch not found', code: 'BRANCH_NOT_FOUND' });
    return;
  }
  res.json(branch);
}

/** `?branchId=`: a live branch's id, `null` when absent; `undefined` when it names no live branch. */
async function readBranchParam(req: Request): Promise<string | null | undefined> {
  const id = req.query.branchId;
  if (typeof id !== 'string' || !id) return null;
  return (await Branch.exists({ id, ...APP_VISIBLE_BRANCH })) ? id : undefined;
}

function refuseBranch(res: Response) {
  res.status(404).json({ error: 'Branch not found', code: 'BRANCH_NOT_FOUND' });
}

/** Drops what the app must not see of a resolved item. */
function plain<T extends { listed?: boolean }>({ listed: _listed, ...rest }: T) {
  return rest;
}

type AppItem = { id: string; price: number; sizes?: unknown };

/**
 * The menu. Without `?branchId` it is the chain catalogue at chain prices;
 * with it, only what that branch sells, at its prices (docs/branches-plan.md).
 * `imageUrl` is a path on this API (`/uploads/…`), to be joined onto the API's
 * base URL by the app.
 */
export async function listMenu(req: Request, res: Response) {
  const branchId = await readBranchParam(req);
  if (branchId === undefined) {
    refuseBranch(res);
    return;
  }
  const { category } = req.query;
  const unlisted = branchId ? await unlistedAt(branchId) : [];
  const filter = andFilters(
    ORDERABLE,
    // Chain items, plus the branch's own; never another branch's.
    menuScope(branchId),
    unlisted.length ? { id: { $nin: unlisted } } : null,
    oneOf(MENU_CATEGORIES, category) ? { category } : null,
    searchFilter(req.query.search, ['name', 'category', 'origin'])
  );
  const page = await paginate<AppItem>(MenuItem, filter, readPageQuery(req), { projection: ITEM_FIELDS, sort: { category: 1, name: 1, _id: 1 } });
  // Items whose every size is off at the branch are filtered in `unlistedAt` too,
  // so each resolved item here is listed.
  res.json({ ...page, docs: (await itemsAt(branchId, page.docs)).map(plain).map(appItem) });
}

export async function getMenuItem(req: Request, res: Response) {
  const branchId = await readBranchParam(req);
  if (branchId === undefined) {
    refuseBranch(res);
    return;
  }
  const item = await MenuItem.findOne({ id: req.params.id, ...ORDERABLE, ...menuScope(branchId) }, ITEM_FIELDS).lean();
  const [resolved] = item ? await itemsAt(branchId, [item]) : [];
  if (!resolved || !resolved.listed) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }
  res.json(appItem(plain(resolved)));
}

/**
 * Ids of chain items the branch does not sell: switched off there, or every
 * size off there. Kept as an exclusion so paging stays a single query.
 */
async function unlistedAt(branchId: string): Promise<string[]> {
  const overrides = await loadOverrides(branchId);
  if (overrides.size === 0) return [];
  const items = await MenuItem.find({ id: { $in: [...overrides.keys()] } }, { _id: 0, id: 1, price: 1, sizes: 1 }).lean();
  return items.filter((i) => !resolveItem(i, overrides.get(i.id)!).listed).map((i) => i.id);
}

/** Only the fields the app may see (ITEM_FIELDS) of a full item. */
function visible(item: Record<string, unknown>) {
  const out: Record<string, unknown> = {};
  for (const [k, on] of Object.entries(ITEM_FIELDS)) if (on && k in item) out[k] = item[k];
  return out as AppItem;
}

/**
 * `GET /menu/top?branchId=&limit=` — the best sellers of the last 30 days
 * (at that branch, or chain-wide), at that branch's prices. Topped up with
 * items the system picks at random (the same all day) while too little has
 * sold. Each item says why it is there: `topSeller` true, with `sold` units,
 * or false for a pick.
 */
export async function listTopSellers(req: Request, res: Response) {
  const branchId = await readBranchParam(req);
  if (branchId === undefined) {
    refuseBranch(res);
    return;
  }
  const rows = await topSellers({ branchId, limit: readLimit(req.query.limit) });
  res.json({
    docs: rows.map((r) => ({ ...appItem(visible(r.item as unknown as Record<string, unknown>)), topSeller: r.reason === 'top', sold: r.sold })),
  });
}
