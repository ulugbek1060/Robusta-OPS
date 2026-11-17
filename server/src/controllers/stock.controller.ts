import type { Request, Response } from 'express';
import { PRODUCT_CATEGORIES, Product } from '../models/Product.js';
import { andFilters, searchFilter } from '../lib/pagination.js';
import { oneOf, trimmedText } from '../lib/parse.js';
import { LOW_STOCK, changeShelf, fixCost, freeOf, labelled, loadStock, priceAt, stockKey, type Actor, type Need } from '../lib/stock.js';
import { canSeeCosts, readCost, withoutCosts } from '../lib/costs.js';

/**
 * The branch panel's shelf (docs/products.md): what this branch sells, how
 * many are left, and the three ways staff change a count. Products themselves
 * and their prices are the owner's.
 */

const MAX_MOVE = 10_000;

export function actorOf(req: Request): Actor {
  if (req.staff) return { by: req.staff.workerId, byName: req.staff.name };
  return { by: 'owner', byName: req.owner?.name ?? 'Owner' };
}

type ShelfDoc = Awaited<ReturnType<typeof shelfProducts>>[number];

/** Live products with each variant as this branch has it. Variants the owner unlisted here are left out. */
async function shelfProducts(branchId: string, filter: Record<string, unknown>) {
  const products = await Product.find(andFilters({ archived: { $ne: true } }, filter), { _id: 0, ikpuCode: 0, packageCode: 0 })
    .sort({ category: 1, name: 1, _id: 1 })
    .lean();
  const stock = await loadStock(branchId, products.map((p) => p.id));
  return products
    .map((p) => ({
      ...p,
      variants: p.variants
        .map((v) => {
          const row = stock.get(stockKey(p.id, v.id)) ?? null;
          const free = freeOf(row);
          return {
            ...v,
            price: priceAt(v, row),
            listed: row?.listed !== false,
            qty: row?.qty ?? 0,
            reserved: row?.reserved ?? 0,
            free,
            low: free > 0 && free < LOW_STOCK,
            // Costs: stripped below for anyone who may not see them.
            avgCost: row?.avgCost ?? null,
            stockValue: row?.avgCost != null ? (row?.qty ?? 0) * row.avgCost : null,
          };
        })
        .filter((v) => v.listed),
    }))
    .filter((p) => p.variants.length > 0);
}

/** The shelf as this person may see it: costs only for the owner and managers. */
function visibleShelf(docs: ShelfDoc[], costs: boolean) {
  if (costs) return docs;
  return docs.map((p) => ({ ...withoutCosts(p), variants: p.variants.map((v) => withoutCosts(v)) }));
}

/** `GET /products?q=&category=&low=true` — this branch's shelf. */
export async function listShelf(req: Request, res: Response) {
  const branchId = req.branchId as string;
  const { category } = req.query;
  let docs: ShelfDoc[] = await shelfProducts(
    branchId,
    andFilters(oneOf(PRODUCT_CATEGORIES, category) ? { category } : null, searchFilter(req.query.q, ['name', 'origin', 'variants.sku', 'variants.barcode']))
  );
  if (req.query.low === 'true') docs = docs.filter((p) => p.variants.some((v) => v.free < LOW_STOCK));
  const costs = await canSeeCosts(req);
  res.json({ docs: visibleShelf(docs, costs), lowStock: LOW_STOCK, canSeeCosts: costs });
}

/** `GET /products/by-barcode/:code` — the product and variant a scanned code belongs to. */
export async function findByBarcode(req: Request, res: Response) {
  const code = String(req.params.code ?? '').trim();
  const [product] = code ? await shelfProducts(req.branchId as string, { 'variants.barcode': code }) : [];
  const variant = product?.variants.find((v) => v.barcode === code);
  if (!product || !variant) {
    res.status(404).json({ error: 'No product has that barcode.', code: 'BARCODE_UNKNOWN' });
    return;
  }
  res.json({ product: visibleShelf([product], await canSeeCosts(req))[0], variantId: variant.id });
}

/** `POST /stock/receive|writeoff|adjust { productId, variantId, qty, note? }` */
export function moveShelf(reason: 'receive' | 'writeoff' | 'adjust') {
  return async (req: Request, res: Response) => {
    const body = (req.body ?? {}) as Record<string, unknown>;
    const qty = Number(body.qty);
    const min = reason === 'adjust' ? 0 : 1;
    if (!Number.isInteger(qty) || qty < min || qty > MAX_MOVE) {
      res.status(400).json({ error: `Quantity must be a whole number from ${min} to ${MAX_MOVE}.` });
      return;
    }
    const note = trimmedText(body.note).slice(0, 300);
    const unitCost = reason === 'receive' ? readCost(body.unitCost) : null;
    if (unitCost === undefined) {
      res.status(400).json({ error: 'The price of one unit must be a whole sum above zero, or left empty.', code: 'INVALID_COST' });
      return;
    }
    if (reason === 'writeoff' && !note) {
      res.status(400).json({ error: 'Say why it is written off.', code: 'NOTE_REQUIRED' });
      return;
    }
    const need = await labelled({ productId: String(body.productId ?? ''), variantId: String(body.variantId ?? ''), qty });
    if (!need) {
      res.status(404).json({ error: 'Product not found' });
      return;
    }
    const result = await changeShelf(req.branchId as string, need, reason, actorOf(req), note, {
      unitCost,
      supplier: trimmedText(body.supplier).slice(0, 120),
      invoiceNo: trimmedText(body.invoiceNo).slice(0, 60),
    });
    if (!result.ok) {
      const { ok: _ok, status, ...rest } = result;
      res.status(status).json(rest);
      return;
    }
    const row = { ...result.row, free: freeOf(result.row) };
    res.json((await canSeeCosts(req)) ? row : withoutCosts(row));
  };
}

const MAX_BATCH = 100;

/**
 * `POST /stock/receive-batch { supplier, invoiceNo, note, lines: [{ productId, variantId, qty, unitCost }] }`
 * — one delivery note. Every line is checked before any is written, so a bad
 * line stops the whole note rather than half of it.
 */
export async function receiveBatch(req: Request, res: Response) {
  const body = (req.body ?? {}) as Record<string, unknown>;
  const lines = Array.isArray(body.lines) ? body.lines : [];
  if (lines.length === 0 || lines.length > MAX_BATCH) {
    res.status(400).json({ error: `Add from 1 to ${MAX_BATCH} lines.`, code: 'INVALID_LINES' });
    return;
  }
  const ready: { need: Need; unitCost: number | null }[] = [];
  for (const [lineIndex, raw] of lines.entries()) {
    const line = (raw ?? {}) as Record<string, unknown>;
    const qty = Number(line.qty);
    if (!Number.isInteger(qty) || qty < 1 || qty > MAX_MOVE) {
      res.status(400).json({ error: `Quantity must be a whole number from 1 to ${MAX_MOVE}.`, lineIndex });
      return;
    }
    const unitCost = readCost(line.unitCost);
    if (unitCost === undefined) {
      res.status(400).json({ error: 'The price of one unit must be a whole sum above zero, or left empty.', code: 'INVALID_COST', lineIndex });
      return;
    }
    const need = await labelled({ productId: String(line.productId ?? ''), variantId: String(line.variantId ?? ''), qty });
    if (!need) {
      res.status(404).json({ error: 'Product not found', lineIndex });
      return;
    }
    ready.push({ need, unitCost });
  }
  const receipt = { supplier: trimmedText(body.supplier).slice(0, 120), invoiceNo: trimmedText(body.invoiceNo).slice(0, 60) };
  const note = trimmedText(body.note).slice(0, 300);
  const actor = actorOf(req);
  for (const { need, unitCost } of ready) {
    await changeShelf(req.branchId as string, need, 'receive', actor, note, { ...receipt, unitCost });
  }
  res.json({
    ok: true,
    lines: ready.length,
    units: ready.reduce((a, r) => a + r.need.qty, 0),
    total: ready.every((r) => r.unitCost !== null) ? ready.reduce((a, r) => a + r.need.qty * (r.unitCost ?? 0), 0) : null,
  });
}

/**
 * `POST /stock/cost { productId, variantId, unitCost, note? }` — the owner sets
 * a variant's average cost at this branch (a wrong receipt price, or the first
 * cost of stock counted before costs were kept).
 */
export async function setCost(req: Request, res: Response) {
  if (!req.owner || req.staff) {
    res.status(403).json({ error: 'Only the owner can correct a cost.', code: 'OWNER_ONLY' });
    return;
  }
  const body = (req.body ?? {}) as Record<string, unknown>;
  const unitCost = readCost(body.unitCost);
  if (unitCost === undefined || unitCost === null) {
    res.status(400).json({ error: 'The price of one unit must be a whole sum above zero, or left empty.', code: 'INVALID_COST' });
    return;
  }
  const need = await labelled({ productId: String(body.productId ?? ''), variantId: String(body.variantId ?? ''), qty: 0 });
  if (!need) {
    res.status(404).json({ error: 'Product not found' });
    return;
  }
  const row = await fixCost(req.branchId as string, need, unitCost, actorOf(req), trimmedText(body.note).slice(0, 300));
  res.json({ ...row, free: freeOf(row) });
}
