import type { Request, Response } from 'express';
import { MENU_CATEGORIES, MenuItem, ROAST_LEVELS } from '../models/MenuItem.js';
import { BranchMenuItem } from '../models/BranchMenuItem.js';
import { atBranchView, loadOverrides } from '../lib/branchMenu.js';
import { slugify, uniqueSlug } from '../lib/ids.js';
import { UPLOAD_ROUTE, removeUploadedFile } from '../lib/upload.js';
import { andFilters, archivedScope, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';
import { oneOf, trimmedText } from '../lib/parse.js';
import { setUnset } from '../lib/update.js';
import { defaultSize, isSizeId, parseSizes, storedSizes, type StoredSize } from '../lib/sizes.js';

const MAX_INGREDIENTS = 40;

type ChainItem = { id: string; price: number; sizes?: unknown };

/**
 * In the branch panel (`req.branchId` set) every item also carries `atBranch`:
 * how this branch sells it — listed here or not, at what price and in which
 * sizes (lib/branchMenu.ts). The item's own fields stay the chain's, so the
 * editor still edits the chain menu.
 */
async function withAtBranch<T extends ChainItem>(req: Request, items: T[]) {
  if (!req.branchId || items.length === 0) return items;
  const overrides = await loadOverrides(req.branchId, items.map((i) => i.id));
  return items.map((i) => ({ ...i, atBranch: atBranchView(i, overrides.get(i.id) ?? null) }));
}

async function oneWithAtBranch<T extends ChainItem>(req: Request, item: T) {
  return (await withAtBranch(req, [item]))[0];
}

function parseCategory(v: unknown): (typeof MENU_CATEGORIES)[number] | undefined {
  return oneOf(MENU_CATEGORIES, v) ? v : undefined;
}

function parseRoast(v: unknown): string | undefined {
  if (v === '' || v === null) return '';
  return oneOf(ROAST_LEVELS, v) ? v : undefined;
}

/** An optional count. `null`/`""`/absent all mean "not recorded". */
function parseCount(v: unknown): { ok: true; value: number | null } | { ok: false } {
  if (v === null || v === undefined || v === '') return { ok: true, value: null };
  const n = Number(v);
  if (!Number.isFinite(n) || n < 0) return { ok: false };
  return { ok: true, value: n };
}

/**
 * The recipe rows. Accepts `["Oat milk", …]` or `[{ name, amount }, …]`, drops
 * blank rows, and caps the list so one request cannot store an unbounded array.
 */
function parseIngredients(v: unknown): { ok: true; value: { name: string; amount: string }[] } | { ok: false } {
  if (!Array.isArray(v)) return { ok: false };
  const rows: { name: string; amount: string }[] = [];
  for (const raw of v) {
    if (typeof raw === 'string') {
      const name = raw.trim();
      if (name) rows.push({ name, amount: '' });
      continue;
    }
    if (!raw || typeof raw !== 'object') continue;
    const row = raw as Record<string, unknown>;
    const name = trimmedText(row.name);
    const amount = trimmedText(row.amount);
    if (name) rows.push({ name, amount });
  }
  if (rows.length > MAX_INGREDIENTS) return { ok: false };
  return { ok: true, value: rows };
}

const COFFEE_COUNTS = ['caffeineMg', 'calories', 'prepMinutes'] as const;

/**
 * Reads the optional detail onto `set`/`unset`. Only fields the caller actually
 * sent are touched, so a partial patch never wipes the rest.
 */
function applyDetail(
  body: Record<string, unknown>,
  set: Record<string, unknown>,
  unset: Record<string, unknown>
): string | null {
  if (typeof body.origin === 'string') set.origin = body.origin.trim();

  if ('roast' in body) {
    const roast = parseRoast(body.roast);
    if (roast === undefined) return `Roast must be one of ${ROAST_LEVELS.join(', ')}, or blank.`;
    set.roast = roast;
  }

  for (const key of COFFEE_COUNTS) {
    if (!(key in body)) continue;
    const parsed = parseCount(body[key]);
    if (!parsed.ok) return 'Caffeine, calories and prep time must be zero or more.';
    if (parsed.value === null) unset[key] = '';
    else set[key] = parsed.value;
  }

  if ('ingredients' in body) {
    const parsed = parseIngredients(body.ingredients);
    if (!parsed.ok) return `Ingredients must be a list of at most ${MAX_INGREDIENTS} rows, each with a name.`;
    set.ingredients = parsed.value;
  }

  return null;
}

/**
 * The whole chain's menu, paged. There is no branch filter — one catalogue is
 * served by every filial. `?all=true` is what the ticket board and the
 * counter-order picker use.
 */
export async function listMenu(req: Request, res: Response) {
  const category = parseCategory(req.query.category);
  const filter = andFilters(archivedScope(req.query.scope), category ? { category } : null, searchFilter(req.query.q, ['name', 'category', 'origin']));
  const page = await paginate<ChainItem>(MenuItem, filter, readPageQuery(req), { sort: { category: 1, name: 1, _id: 1 } });
  res.json({ ...page, docs: await withAtBranch(req, page.docs) });
}

export async function getMenuItem(req: Request, res: Response) {
  const item = await MenuItem.findOne({ id: req.params.id }, { _id: 0 }).lean();
  if (!item) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }
  res.json(item);
}

/**
 * Reads `sizes` from the body when sent. With at least one size on, the item's
 * `price` follows its default size; the returned `price` says what to store.
 */
function readSizes(
  body: Record<string, unknown>,
  current: StoredSize[]
): { ok: true; sizes: StoredSize[]; changed: boolean; price: number | null } | { ok: false; error: string } {
  let sizes = current;
  let changed = false;
  if ('sizes' in body && body.sizes !== undefined) {
    const parsed = parseSizes(body.sizes);
    if (!parsed.ok) return parsed;
    sizes = parsed.value;
    changed = true;
  }
  return { ok: true, sizes, changed, price: defaultSize({ sizes })?.price ?? null };
}

export async function createMenuItem(req: Request, res: Response) {
  const body = req.body as Record<string, unknown>;
  const name = trimmedText(body.name);
  const category = parseCategory(body.category) ?? 'Coffee';
  const description = trimmedText(body.description);

  const sized = readSizes(body, []);
  if (!sized.ok) {
    res.status(400).json({ error: sized.error });
    return;
  }
  // With sizes on, the default size sets the price; otherwise it is typed in.
  const price = sized.price ?? Number(body.price);

  if (!name || !Number.isFinite(price) || price <= 0) {
    res.status(400).json({ error: 'Name and a price greater than zero are required.' });
    return;
  }

  const set: Record<string, unknown> = {};
  const unset: Record<string, unknown> = {};
  const detailError = applyDetail(body, set, unset);
  if (detailError) {
    res.status(400).json({ error: detailError });
    return;
  }

  const id = await uniqueSlug(slugify(name), (candidate) => MenuItem.exists({ id: candidate }).then(Boolean));
  const item = await MenuItem.create({
    id,
    name,
    price,
    sizes: sized.sizes,
    category,
    description,
    ...set,
    available: body.available !== false,
  });
  res.status(201).json(await oneWithAtBranch(req, item.toObject()));
}

export async function updateMenuItem(req: Request, res: Response) {
  const body = req.body as Record<string, unknown>;
  const set: Record<string, unknown> = {};
  const unset: Record<string, unknown> = {};

  const existing = await MenuItem.findOne({ id: req.params.id }, { sizes: 1 }).lean();
  if (!existing) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }

  if (typeof body.name === 'string' && body.name.trim()) set.name = body.name.trim();
  if (typeof body.description === 'string') set.description = body.description.trim();
  const category = parseCategory(body.category);
  if (category) set.category = category;
  if (body.price !== undefined) {
    const price = Number(body.price);
    if (!Number.isFinite(price) || price <= 0) {
      res.status(400).json({ error: 'Price must be greater than zero.' });
      return;
    }
    set.price = price;
  }

  const sized = readSizes(body, storedSizes(existing));
  if (!sized.ok) {
    res.status(400).json({ error: sized.error });
    return;
  }
  if (sized.changed) set.sizes = sized.sizes;
  // A sized item's price is its default size's, whatever else was sent.
  if (sized.price !== null) set.price = sized.price;

  if (typeof body.available === 'boolean') set.available = body.available;
  if (typeof body.archived === 'boolean') set.archived = body.archived;

  const detailError = applyDetail(body, set, unset);
  if (detailError) {
    res.status(400).json({ error: detailError });
    return;
  }

  const item = await MenuItem.findOneAndUpdate({ id: req.params.id }, setUnset(set, unset), { new: true, projection: { _id: 0 } }).lean();
  if (!item) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }
  res.json(await oneWithAtBranch(req, item));
}

/**
 * Switches one size on or off — the quick toggle on the menu list.
 * `PATCH /menu/:id/sizes/:sizeId { enabled }`. Switching a size on that has no
 * price yet is refused; set its price in the item editor first.
 */
export async function setSizeEnabled(req: Request, res: Response) {
  const { id, sizeId } = req.params;
  const enabled = (req.body as { enabled?: unknown } | undefined)?.enabled;
  if (!isSizeId(sizeId)) {
    res.status(400).json({ error: 'Size must be one of S, M, L.' });
    return;
  }
  if (typeof enabled !== 'boolean') {
    res.status(400).json({ error: 'enabled must be true or false.' });
    return;
  }

  const existing = await MenuItem.findOne({ id }, { sizes: 1 }).lean();
  if (!existing) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }

  const sizes = storedSizes(existing);
  const current = sizes.find((s) => s.id === sizeId);
  if (enabled && !(current && current.price > 0)) {
    res.status(400).json({ error: 'Set a price for this size before switching it on.', code: 'SIZE_PRICE_REQUIRED' });
    return;
  }
  const next = current
    ? sizes.map((s) => (s.id === sizeId ? { ...s, enabled } : s))
    : sizes; // switching off a size that was never set up changes nothing

  const set: Record<string, unknown> = { sizes: next };
  const price = defaultSize({ sizes: next })?.price;
  if (price !== undefined) set.price = price;

  const item = await MenuItem.findOneAndUpdate({ id }, { $set: set }, { new: true, projection: { _id: 0 } }).lean();
  res.json(item ? await oneWithAtBranch(req, item) : item);
}

export async function deleteMenuItem(req: Request, res: Response) {
  const item = await MenuItem.findOneAndDelete({ id: req.params.id }).lean();
  if (!item) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }
  // The photo goes with it, or the directory fills up with orphans; so do the
  // branches' own prices for it.
  removeUploadedFile(item.imageUrl);
  await BranchMenuItem.deleteMany({ menuItemId: item.id });
  res.json({ ok: true });
}

/* — the photo — */

/** Replaces the item's image, deleting whatever it had before. */
export async function setMenuImage(req: Request, res: Response) {
  const file = req.file;
  if (!file) {
    res.status(400).json({ error: 'Choose a JPG, PNG or WebP image under 2MB.' });
    return;
  }

  const existing = await MenuItem.findOne({ id: req.params.id }).lean();
  if (!existing) {
    // Nothing to attach it to, so do not keep the bytes.
    removeUploadedFile(`${UPLOAD_ROUTE}/${file.filename}`);
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }

  const item = await MenuItem.findOneAndUpdate(
    { id: req.params.id },
    { $set: { imageUrl: `${UPLOAD_ROUTE}/${file.filename}` } },
    { new: true, projection: { _id: 0 } }
  ).lean();

  removeUploadedFile(existing.imageUrl);
  res.json(item);
}

export async function deleteMenuImage(req: Request, res: Response) {
  const existing = await MenuItem.findOne({ id: req.params.id }).lean();
  if (!existing) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }

  const item = await MenuItem.findOneAndUpdate(
    { id: req.params.id },
    { $set: { imageUrl: '' } },
    { new: true, projection: { _id: 0 } }
  ).lean();

  removeUploadedFile(existing.imageUrl);
  res.json(item);
}
