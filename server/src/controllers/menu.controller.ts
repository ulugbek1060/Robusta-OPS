import type { Request, Response } from 'express';
import { MENU_CATEGORIES, MenuItem, ROAST_LEVELS } from '../models/MenuItem.js';
import { slugify, uniqueSlug } from '../lib/ids.js';
import { UPLOAD_ROUTE, removeUploadedFile } from '../lib/upload.js';
import { andFilters, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';

const MAX_INGREDIENTS = 40;

function parseCategory(v: unknown): (typeof MENU_CATEGORIES)[number] | undefined {
  return typeof v === 'string' && (MENU_CATEGORIES as readonly string[]).includes(v) ? (v as (typeof MENU_CATEGORIES)[number]) : undefined;
}

function parseRoast(v: unknown): string | undefined {
  if (v === '' || v === null) return '';
  return typeof v === 'string' && (ROAST_LEVELS as readonly string[]).includes(v) ? v : undefined;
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
    const name = typeof row.name === 'string' ? row.name.trim() : '';
    const amount = typeof row.amount === 'string' ? row.amount.trim() : '';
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
  const query = readPageQuery(req);
  const scope = req.query.scope;
  const archived = scope === 'archived' ? { archived: true } : scope === 'all' ? null : { archived: { $ne: true } };
  const category = parseCategory(req.query.category);
  const filter = andFilters(archived, category ? { category } : null, searchFilter(req.query.q, ['name', 'category', 'origin']));
  res.json(await paginate(MenuItem, filter, query, { sort: { category: 1, name: 1, _id: 1 } }));
}

export async function getMenuItem(req: Request, res: Response) {
  const item = await MenuItem.findOne({ id: req.params.id }, { _id: 0 }).lean();
  if (!item) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }
  res.json(item);
}

export async function createMenuItem(req: Request, res: Response) {
  const body = req.body as Record<string, unknown>;
  const name = typeof body.name === 'string' ? body.name.trim() : '';
  const price = Number(body.price);
  const category = parseCategory(body.category) ?? 'Coffee';
  const description = typeof body.description === 'string' ? body.description.trim() : '';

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
    category,
    description,
    ...set,
    available: body.available !== false,
  });
  res.status(201).json(item);
}

export async function updateMenuItem(req: Request, res: Response) {
  const body = req.body as Record<string, unknown>;
  const set: Record<string, unknown> = {};
  const unset: Record<string, unknown> = {};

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
  if (typeof body.available === 'boolean') set.available = body.available;
  if (typeof body.archived === 'boolean') set.archived = body.archived;

  const detailError = applyDetail(body, set, unset);
  if (detailError) {
    res.status(400).json({ error: detailError });
    return;
  }

  const update: Record<string, unknown> = {};
  if (Object.keys(set).length) update.$set = set;
  if (Object.keys(unset).length) update.$unset = unset;

  const item = await MenuItem.findOneAndUpdate({ id: req.params.id }, update, { new: true, projection: { _id: 0 } }).lean();
  if (!item) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }
  res.json(item);
}

export async function deleteMenuItem(req: Request, res: Response) {
  const item = await MenuItem.findOneAndDelete({ id: req.params.id }).lean();
  if (!item) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }
  // The photo goes with it, or the directory fills up with orphans.
  removeUploadedFile(item.imageUrl);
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
