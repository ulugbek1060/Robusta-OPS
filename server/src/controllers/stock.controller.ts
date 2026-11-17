import type { Request, Response } from 'express';
import { PRODUCT_CATEGORIES, Product } from '../models/Product.js';
import { andFilters, searchFilter } from '../lib/pagination.js';
import { oneOf, trimmedText } from '../lib/parse.js';
import { LOW_STOCK, changeShelf, freeOf, labelled, loadStock, priceAt, stockKey, type Actor } from '../lib/stock.js';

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
          };
        })
        .filter((v) => v.listed),
    }))
    .filter((p) => p.variants.length > 0);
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
  res.json({ docs, lowStock: LOW_STOCK });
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
  res.json({ product, variantId: variant.id });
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
    if (reason === 'writeoff' && !note) {
      res.status(400).json({ error: 'Say why it is written off.', code: 'NOTE_REQUIRED' });
      return;
    }
    const need = await labelled({ productId: String(body.productId ?? ''), variantId: String(body.variantId ?? ''), qty });
    if (!need) {
      res.status(404).json({ error: 'Product not found' });
      return;
    }
    const result = await changeShelf(req.branchId as string, need, reason, actorOf(req), note);
    if (!result.ok) {
      const { ok: _ok, status, ...rest } = result;
      res.status(status).json(rest);
      return;
    }
    res.json({ ...result.row, free: freeOf(result.row) });
  };
}
