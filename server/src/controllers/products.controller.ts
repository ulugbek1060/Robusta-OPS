import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';
import { BranchStock } from '../models/BranchStock.js';
import { PROCESS_METHODS, PRODUCT_CATEGORIES, Product } from '../models/Product.js';
import { ROAST_LEVELS } from '../models/MenuItem.js';
import { StockMove, STOCK_REASONS } from '../models/StockMove.js';
import { slugify, uniqueSlug } from '../lib/ids.js';
import { andFilters, archivedScope, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';
import { oneOf, trimmedText } from '../lib/parse.js';
import { setUnset } from '../lib/update.js';
import { UPLOAD_ROUTE, removeUploadedFile } from '../lib/upload.js';
import { freeOf, orderedGrinds, stockKey, type StockRow } from '../lib/stock.js';
import { DAY_MS } from '../lib/time.js';
import { canSeeCosts, readCost, withoutCosts } from '../lib/costs.js';

/**
 * The owner's shop catalogue (docs/products.md): packaged goods, their
 * variants, fiscal codes and where each is sold at what price. Branches only
 * count stock (stock.controller.ts); they never edit a product.
 */

const MAX_VARIANTS = 10;
const MAX_NOTES = 10;
const MAX_IMAGES = 5;

interface VariantIn {
  id: string;
  label: string;
  weightG?: number;
  price: number;
  defaultCost: number | null;
  sku: string;
  barcode: string;
  enabled: boolean;
}

function notFound(res: Response) {
  res.status(404).json({ error: 'Product not found' });
}

function optionalNumber(v: unknown, min: number, max: number): { ok: true; value: number | null } | { ok: false } {
  if (v === null || v === undefined || v === '') return { ok: true, value: null };
  const n = Number(v);
  return Number.isFinite(n) && n >= min && n <= max ? { ok: true, value: n } : { ok: false };
}

/**
 * Reads the variant table. Ids of variants that already exist are kept (their
 * stock hangs off them); a new row gets an id from its label.
 */
function parseVariants(v: unknown, current: { id: string }[]): { ok: true; value: VariantIn[] } | { ok: false; error: string } {
  if (!Array.isArray(v) || v.length === 0) return { ok: false, error: 'Add at least one variant with a label and a price.' };
  if (v.length > MAX_VARIANTS) return { ok: false, error: `At most ${MAX_VARIANTS} variants.` };
  const known = new Set(current.map((c) => c.id));
  const out: VariantIn[] = [];
  const used = new Set<string>();
  for (const raw of v) {
    const row = (raw ?? {}) as Record<string, unknown>;
    const label = trimmedText(row.label);
    const price = Number(row.price);
    if (!label || !Number.isFinite(price) || price <= 0) return { ok: false, error: 'Every variant needs a label and a price greater than zero.' };
    const weight = optionalNumber(row.weightG, 1, 100_000);
    if (!weight.ok) return { ok: false, error: 'Weight must be between 1 and 100000 g.' };
    const cost = readCost(row.defaultCost);
    if (cost === undefined) return { ok: false, error: 'The price of one unit must be a whole sum above zero, or left empty.' };

    let id = typeof row.id === 'string' && known.has(row.id) && !used.has(row.id) ? row.id : '';
    if (!id) {
      // A new row never takes an existing variant's id, or it would inherit that variant's stock.
      const base = slugify(label);
      id = base;
      for (let n = 2; used.has(id) || known.has(id); n++) id = `${base}-${n}`;
    }
    used.add(id);
    out.push({
      id,
      label,
      ...(weight.value ? { weightG: Math.round(weight.value) } : {}),
      price: Math.round(price),
      defaultCost: cost,
      sku: trimmedText(row.sku),
      barcode: trimmedText(row.barcode).replace(/\s+/g, ''),
      enabled: row.enabled !== false,
    });
  }
  const barcodes = out.map((x) => x.barcode).filter(Boolean);
  if (new Set(barcodes).size !== barcodes.length) return { ok: false, error: 'Each barcode can be used only once.' };
  return { ok: true, value: out };
}

/** Reads every optional field that was sent onto `set`/`unset`. */
function applyFields(body: Record<string, unknown>, set: Record<string, unknown>, unset: Record<string, unknown>): string | null {
  if (typeof body.name === 'string') {
    if (!body.name.trim()) return 'Product name is required.';
    set.name = body.name.trim();
  }
  if ('category' in body) {
    if (!oneOf(PRODUCT_CATEGORIES, body.category)) return `Category must be one of ${PRODUCT_CATEGORIES.join(', ')}.`;
    set.category = body.category;
  }
  for (const key of ['description', 'origin', 'ikpuCode', 'packageCode'] as const) {
    if (typeof body[key] === 'string') set[key] = (body[key] as string).trim();
  }
  if ('process' in body) {
    if (body.process !== '' && body.process !== null && !oneOf(PROCESS_METHODS, body.process)) return `Process must be one of ${PROCESS_METHODS.join(', ')}, or blank.`;
    set.process = body.process || '';
  }
  if ('roast' in body) {
    if (body.roast !== '' && body.roast !== null && !oneOf(ROAST_LEVELS, body.roast)) return `Roast must be one of ${ROAST_LEVELS.join(', ')}, or blank.`;
    set.roast = body.roast || '';
  }
  for (const key of ['arabicaPercent', 'scaScore'] as const) {
    if (!(key in body)) continue;
    const n = optionalNumber(body[key], 0, 100);
    if (!n.ok) return 'Arabica share and SCA score must be between 0 and 100.';
    if (n.value === null) unset[key] = '';
    else set[key] = n.value;
  }
  if ('tasteNotes' in body) {
    if (!Array.isArray(body.tasteNotes)) return 'Taste notes must be a list.';
    const notes = [...new Set(body.tasteNotes.map(trimmedText).filter(Boolean))];
    if (notes.length > MAX_NOTES) return `At most ${MAX_NOTES} taste notes.`;
    set.tasteNotes = notes;
  }
  if ('grindOptions' in body) {
    if (!Array.isArray(body.grindOptions)) return 'Grind options must be a list.';
    set.grindOptions = orderedGrinds(body.grindOptions);
  }
  if (typeof body.active === 'boolean') set.active = body.active;
  if (typeof body.archived === 'boolean') set.archived = body.archived;
  return null;
}

/** A barcode another product already uses, or null. */
async function barcodeTaken(variants: VariantIn[], productId: string | null): Promise<string | null> {
  const codes = variants.map((v) => v.barcode).filter(Boolean);
  if (codes.length === 0) return null;
  const other = await Product.findOne({ 'variants.barcode': { $in: codes }, ...(productId ? { id: { $ne: productId } } : {}) }, { _id: 0, name: 1, variants: 1 }).lean();
  if (!other) return null;
  return other.variants.find((v) => codes.includes(v.barcode))?.barcode ?? null;
}

/** Units per variant across every branch: on the shelf, held, free. */
async function stockTotals(productIds: string[]) {
  const rows = await BranchStock.find({ productId: { $in: productIds } }, { _id: 0 }).lean<StockRow[]>();
  const out = new Map<string, { qty: number; reserved: number; free: number }>();
  for (const r of rows) {
    const key = stockKey(r.productId, r.variantId);
    const t = out.get(key) ?? { qty: 0, reserved: 0, free: 0 };
    t.qty += r.qty;
    t.reserved += r.reserved;
    t.free += freeOf(r);
    out.set(key, t);
  }
  return out;
}

type Listed = { id: string; variants: { id: string }[] };

async function withTotals<T extends Listed>(products: T[]) {
  const totals = await stockTotals(products.map((p) => p.id));
  return products.map((p) => ({
    ...p,
    variants: p.variants.map((v) => ({ ...v, stock: totals.get(stockKey(p.id, v.id)) ?? { qty: 0, reserved: 0, free: 0 } })),
  }));
}

export async function listProducts(req: Request, res: Response) {
  const { category } = req.query;
  const filter = andFilters(
    archivedScope(req.query.scope),
    oneOf(PRODUCT_CATEGORIES, category) ? { category } : null,
    searchFilter(req.query.q, ['name', 'origin', 'variants.sku', 'variants.barcode'])
  );
  const page = await paginate<Listed>(Product, filter, readPageQuery(req), { sort: { category: 1, name: 1, _id: 1 } });
  res.json({ ...page, docs: await withTotals(page.docs) });
}

export async function getProduct(req: Request, res: Response) {
  const product = await Product.findOne({ id: req.params.id }, { _id: 0 }).lean();
  if (!product) {
    notFound(res);
    return;
  }
  res.json((await withTotals([product]))[0]);
}

export async function createProduct(req: Request, res: Response) {
  const body = (req.body ?? {}) as Record<string, unknown>;
  const name = trimmedText(body.name);
  if (!name) {
    res.status(400).json({ error: 'Product name is required.' });
    return;
  }
  const variants = parseVariants(body.variants, []);
  if (!variants.ok) {
    res.status(400).json({ error: variants.error });
    return;
  }
  const set: Record<string, unknown> = {};
  const fieldError = applyFields({ ...body, archived: undefined }, set, {});
  if (fieldError) {
    res.status(400).json({ error: fieldError });
    return;
  }
  const taken = await barcodeTaken(variants.value, null);
  if (taken) {
    res.status(409).json({ error: 'Another product already uses that barcode.', code: 'BARCODE_TAKEN', barcode: taken });
    return;
  }
  const id = await uniqueSlug(slugify(name), (candidate) => Product.exists({ id: candidate }).then(Boolean));
  const product = await Product.create({ category: 'beans', ...set, id, name, variants: variants.value });
  const { _id, ...plain } = product.toObject();
  res.status(201).json((await withTotals([plain]))[0]);
}

export async function updateProduct(req: Request, res: Response) {
  const body = (req.body ?? {}) as Record<string, unknown>;
  const existing = await Product.findOne({ id: req.params.id }, { _id: 0 }).lean();
  if (!existing) {
    notFound(res);
    return;
  }

  const set: Record<string, unknown> = {};
  const unset: Record<string, unknown> = {};
  const fieldError = applyFields(body, set, unset);
  if (fieldError) {
    res.status(400).json({ error: fieldError });
    return;
  }

  if ('variants' in body) {
    const variants = parseVariants(body.variants, existing.variants);
    if (!variants.ok) {
      res.status(400).json({ error: variants.error });
      return;
    }
    // A variant with goods on a shelf cannot just vanish — its stock would be
    // orphaned. It can be switched off instead.
    const keptIds = new Set(variants.value.map((v) => v.id));
    const dropped = existing.variants.filter((v) => !keptIds.has(v.id)).map((v) => v.id);
    if (dropped.length) {
      const stocked = await BranchStock.findOne({ productId: existing.id, variantId: { $in: dropped }, $or: [{ qty: { $gt: 0 } }, { reserved: { $gt: 0 } }] }).lean();
      if (stocked) {
        res.status(409).json({ error: 'A branch still has that variant in stock. Switch it off instead of removing it.', code: 'VARIANT_IN_STOCK', variantId: stocked.variantId });
        return;
      }
    }
    const taken = await barcodeTaken(variants.value, existing.id);
    if (taken) {
      res.status(409).json({ error: 'Another product already uses that barcode.', code: 'BARCODE_TAKEN', barcode: taken });
      return;
    }
    set.variants = variants.value;
    if (dropped.length) await BranchStock.deleteMany({ productId: existing.id, variantId: { $in: dropped } });
  }

  // Reordering photos: the same set, in a new order (the first is the main one).
  if ('imageUrls' in body) {
    const next = Array.isArray(body.imageUrls) ? body.imageUrls.filter((u): u is string => typeof u === 'string') : null;
    const same = next && next.length === existing.imageUrls.length && next.every((u) => existing.imageUrls.includes(u));
    if (!same) {
      res.status(400).json({ error: 'imageUrls can only reorder the photos already uploaded.' });
      return;
    }
    set.imageUrls = next;
  }

  const product = await Product.findOneAndUpdate({ id: existing.id }, setUnset(set, unset), { new: true, projection: { _id: 0 } }).lean();
  if (!product) {
    notFound(res);
    return;
  }
  res.json((await withTotals([product]))[0]);
}

/**
 * Archives the product: it leaves the app and the panels, and old tickets keep
 * their snapshot. Goods held for accepted orders block it. `active` is left
 * as it was, so restoring brings the product back exactly as before.
 */
export async function archiveProduct(req: Request, res: Response) {
  const held = await BranchStock.findOne({ productId: req.params.id, reserved: { $gt: 0 } }).lean();
  if (held) {
    res.status(409).json({ error: 'Accepted orders are still waiting for this product.', code: 'PRODUCT_HELD' });
    return;
  }
  const product = await Product.findOneAndUpdate({ id: req.params.id }, { $set: { archived: true } }, { new: true, projection: { _id: 0 } }).lean();
  if (!product) {
    notFound(res);
    return;
  }
  res.json({ ok: true });
}

/**
 * `POST /products/:id/restore` — back from the archive, on sale again if it
 * was on sale before. Its shelf counts were kept while it was archived.
 */
export async function restoreProduct(req: Request, res: Response) {
  const product = await Product.findOneAndUpdate({ id: req.params.id, archived: true }, { $set: { archived: false } }, { new: true, projection: { _id: 0 } }).lean();
  if (!product) {
    if (await Product.exists({ id: req.params.id })) res.status(409).json({ error: 'This product is not archived.', code: 'NOT_ARCHIVED' });
    else notFound(res);
    return;
  }
  res.json((await withTotals([product]))[0]);
}

/* — photos — */

export async function addProductImage(req: Request, res: Response) {
  const file = req.file;
  if (!file) {
    res.status(400).json({ error: 'Choose a JPG, PNG or WebP image under 2MB.' });
    return;
  }
  const url = `${UPLOAD_ROUTE}/${file.filename}`;
  const product = await Product.findOneAndUpdate(
    { id: req.params.id, [`imageUrls.${MAX_IMAGES - 1}`]: { $exists: false } },
    { $push: { imageUrls: url } },
    { new: true, projection: { _id: 0 } }
  ).lean();
  if (!product) {
    removeUploadedFile(url);
    if (await Product.exists({ id: req.params.id })) res.status(400).json({ error: `At most ${MAX_IMAGES} photos per product.` });
    else notFound(res);
    return;
  }
  res.json((await withTotals([product]))[0]);
}

/** `DELETE /products/:id/images?url=/uploads/…` */
export async function deleteProductImage(req: Request, res: Response) {
  const url = typeof req.query.url === 'string' ? req.query.url : '';
  const product = await Product.findOneAndUpdate({ id: req.params.id, imageUrls: url }, { $pull: { imageUrls: url } }, { new: true, projection: { _id: 0 } }).lean();
  if (!product) {
    res.status(404).json({ error: 'Image not found' });
    return;
  }
  removeUploadedFile(url);
  res.json((await withTotals([product]))[0]);
}

/* — where it is sold — */

/** Every live branch with this product's rows: shelf count, hold, own price, listed. */
export async function productStock(req: Request, res: Response) {
  const product = await Product.findOne({ id: req.params.id }, { _id: 0 }).lean();
  if (!product) {
    notFound(res);
    return;
  }
  const [branches, rows] = await Promise.all([
    Branch.find({ archived: { $ne: true } }, { _id: 0, id: 1, name: 1 }).sort({ name: 1 }).lean(),
    BranchStock.find({ productId: product.id }, { _id: 0 }).lean<StockRow[]>(),
  ]);
  const byKey = new Map(rows.map((r) => [`${r.branchId}|${r.variantId}`, r]));
  res.json({
    product: { id: product.id, name: product.name, variants: product.variants },
    branches: branches.map((b) => ({
      id: b.id,
      name: b.name,
      variants: product.variants.map((v) => {
        const r = byKey.get(`${b.id}|${v.id}`);
        return { variantId: v.id, qty: r?.qty ?? 0, reserved: r?.reserved ?? 0, free: freeOf(r), price: r?.price ?? null, listed: r?.listed !== false };
      }),
    })),
  });
}

/**
 * The whole chain's shelves in one go, for the owner's stock table: every live
 * product × variant × branch that has a row.
 */
export async function stockMatrix(_req: Request, res: Response) {
  const [branches, products, rows] = await Promise.all([
    Branch.find({ archived: { $ne: true } }, { _id: 0, id: 1, name: 1 }).sort({ name: 1 }).lean(),
    Product.find({ archived: { $ne: true } }, { _id: 0, id: 1, name: 1, category: 1, variants: 1, imageUrls: 1, active: 1 }).sort({ category: 1, name: 1 }).lean(),
    BranchStock.find({}, { _id: 0 }).lean<StockRow[]>(),
  ]);
  res.json({
    branches,
    products,
    rows: rows.map((r) => ({ ...r, free: freeOf(r) })),
  });
}

/** `PATCH /branches/:id/stock/:productId/:variantId { listed?, price? }` — the owner's say per branch. */
export async function updateBranchStock(req: Request, res: Response) {
  const { id: branchId, productId, variantId } = req.params;
  const body = (req.body ?? {}) as { listed?: unknown; price?: unknown };
  const [branch, product] = await Promise.all([
    Branch.exists({ id: branchId, archived: { $ne: true } }),
    Product.findOne({ id: productId, 'variants.id': variantId }, { _id: 1 }).lean(),
  ]);
  if (!branch || !product) {
    res.status(404).json({ error: !branch ? 'Branch not found' : 'Product not found' });
    return;
  }
  const set: Record<string, unknown> = { updatedAt: new Date() };
  if ('listed' in body) {
    if (typeof body.listed !== 'boolean') {
      res.status(400).json({ error: 'listed must be true or false.' });
      return;
    }
    set.listed = body.listed;
  }
  if ('price' in body) {
    const price = body.price === null || body.price === '' ? null : Number(body.price);
    if (price !== null && (!Number.isFinite(price) || price <= 0)) {
      res.status(400).json({ error: 'Price must be greater than zero.' });
      return;
    }
    set.price = price === null ? null : Math.round(price);
  }
  const row = await BranchStock.findOneAndUpdate(
    { branchId, productId, variantId },
    { $set: set, $setOnInsert: { qty: 0, reserved: 0 } },
    { new: true, upsert: true, projection: { _id: 0 } }
  ).lean<StockRow>();
  res.json({ ...row, free: freeOf(row) });
}

/* — history — */

function queryDate(v: unknown): Date | null {
  if (typeof v !== 'string' || !v) return null;
  const d = new Date(v);
  return Number.isNaN(d.getTime()) ? null : d;
}

/**
 * Stock history, newest first. The owner may filter by `?branchId`; in the
 * branch panel it is always that branch's. `?format=csv` downloads it.
 */
export async function listStockMoves(req: Request, res: Response) {
  const branchId = req.branchId ?? (typeof req.query.branchId === 'string' && req.query.branchId ? req.query.branchId : null);
  const from = queryDate(req.query.from);
  const to = queryDate(req.query.to);
  const at: Record<string, Date> = {};
  if (from) at.$gte = from;
  if (to) at.$lte = new Date(to.getTime() + DAY_MS - 1);
  const filter = andFilters(
    branchId ? { branchId } : null,
    typeof req.query.productId === 'string' && req.query.productId ? { productId: req.query.productId } : null,
    oneOf(STOCK_REASONS, req.query.reason) ? { reason: req.query.reason } : null,
    from || to ? { at } : null
  );

  if (req.query.format === 'csv') {
    const moves = await StockMove.find(filter, { _id: 0 }).sort({ at: -1, _id: -1 }).limit(10_000).lean();
    const cell = (v: unknown) => `"${String(v ?? '').replace(/"/g, '""')}"`;
    const costs = await canSeeCosts(req);
    const head = ['at', 'branchId', 'productId', 'product', 'variant', 'reason', 'delta', 'qtyAfter', 'unitPrice', ...(costs ? ['unitCost', 'costTotal'] : []), 'supplier', 'invoiceNo', 'orderId', 'by', 'note'];
    const body = moves.map((m) =>
      [m.at.toISOString(), m.branchId, m.productId, m.productName, m.variantLabel, m.reason, m.delta, m.qtyAfter, m.unitPrice, ...(costs ? [m.unitCost, m.costTotal] : []), m.supplier, m.invoiceNo, m.orderId, m.byName, m.note]
        .map(cell)
        .join(',')
    );
    res.set('Content-Type', 'text/csv; charset=utf-8');
    res.set('Content-Disposition', 'attachment; filename="stock-moves.csv"');
    res.send(`﻿${[head.join(','), ...body].join('\n')}`);
    return;
  }

  const page = await paginate<Record<string, unknown>>(StockMove, filter, readPageQuery(req), { sort: { at: -1, _id: -1 } });
  const costs = await canSeeCosts(req);
  res.json({ ...page, docs: costs ? page.docs : page.docs.map((m) => withoutCosts(m)), canSeeCosts: costs });
}
