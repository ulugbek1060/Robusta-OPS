import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';
import { BranchStock } from '../models/BranchStock.js';
import { PRODUCT_CATEGORIES, Product } from '../models/Product.js';
import { ROAST_LEVELS } from '../models/MenuItem.js';
import { andFilters, readPageQuery, searchFilter } from '../lib/pagination.js';
import { oneOf } from '../lib/parse.js';
import { APP_VISIBLE_BRANCH } from '../lib/branchVisibility.js';
import { grindView } from '../lib/grind.js';
import { LOW_STOCK, freeOf, loadStock, onSale, orderedGrinds, priceAt, stockKey, type StockRow } from '../lib/stock.js';

/**
 * The shop in the customer app (docs/products.md). Open without an account,
 * like the menu. With `?branchId` every variant says whether that branch has
 * it (`inStock`, `lowStock`) at its price; the exact count is never shown.
 */

// What the app may see of a product. Fiscal codes, SKUs and barcodes stay inside.
const FIELDS = {
  _id: 0,
  id: 1,
  name: 1,
  category: 1,
  description: 1,
  imageUrls: 1,
  origin: 1,
  process: 1,
  roast: 1,
  arabicaPercent: 1,
  tasteNotes: 1,
  scaScore: 1,
  grindOptions: 1,
  variants: 1,
  active: 1,
  archived: 1,
};

const LIVE = { active: { $ne: false }, archived: { $ne: true } };

type Raw = {
  id: string;
  name: string;
  category: string;
  imageUrls?: string[];
  grindOptions?: string[];
  variants: { id: string; label: string; weightG?: number | null; price: number; enabled?: boolean }[];
  active?: boolean;
  archived?: boolean;
  [k: string]: unknown;
};

/**
 * The product as the app reads it, or null when nothing of it is sold there.
 * Without a branch: chain prices, and `inStock` is null (not known).
 */
function appProduct(p: Raw, stock: Map<string, StockRow> | null) {
  const variants = p.variants
    .filter((v) => onSale(p, v, stock?.get(stockKey(p.id, v.id))))
    .map((v) => {
      const row = stock?.get(stockKey(p.id, v.id)) ?? null;
      const free = stock ? freeOf(row) : null;
      return {
        id: v.id,
        label: v.label,
        ...(v.weightG ? { weightG: v.weightG } : {}),
        price: priceAt(v, row),
        inStock: free === null ? null : free > 0,
        lowStock: free === null ? false : free > 0 && free < LOW_STOCK,
      };
    });
  if (variants.length === 0) return null;
  const { active: _a, archived: _r, variants: _v, grindOptions, imageUrls = [], ...rest } = p;
  const inStockOnes = variants.filter((v) => v.inStock !== false);
  return {
    ...rest,
    imageUrl: imageUrls[0] ?? '',
    imageUrls,
    grindOptions: orderedGrinds(grindOptions).map(grindView),
    variants,
    // The cheapest variant, for the list card ("from 95 000").
    priceFrom: Math.min(...(inStockOnes.length ? inStockOnes : variants).map((v) => v.price)),
    inStock: stock ? variants.some((v) => v.inStock) : null,
  };
}

/** `?branchId=`: a live branch's id, null when absent, undefined when it names none. */
async function readBranch(req: Request): Promise<string | null | undefined> {
  const id = req.query.branchId;
  if (typeof id !== 'string' || !id) return null;
  return (await Branch.exists({ id, ...APP_VISIBLE_BRANCH })) ? id : undefined;
}

function refuseBranch(res: Response) {
  res.status(404).json({ error: 'Branch not found', code: 'BRANCH_NOT_FOUND' });
}

async function catalogue(branchId: string | null, filter: Record<string, unknown>) {
  const raw = await Product.find(andFilters(LIVE, filter), FIELDS).sort({ category: 1, name: 1, _id: 1 }).lean<Raw[]>();
  const stock = branchId ? await loadStock(branchId, raw.map((p) => p.id)) : null;
  return raw.map((p) => appProduct(p, stock)).filter((p): p is NonNullable<typeof p> => p !== null);
}

/** `GET /shop/categories?branchId=` — the categories that have something, with counts. */
export async function shopCategories(req: Request, res: Response) {
  const branchId = await readBranch(req);
  if (branchId === undefined) {
    refuseBranch(res);
    return;
  }
  const products = await catalogue(branchId, {});
  const counts = new Map<string, number>();
  for (const p of products) counts.set(p.category, (counts.get(p.category) ?? 0) + 1);
  res.json({ docs: PRODUCT_CATEGORIES.filter((c) => counts.has(c)).map((id) => ({ id, count: counts.get(id)! })) });
}

/**
 * `GET /shop/products?branchId=&category=&search=&roast=&inStock=true` — paged
 * like the menu. The catalogue is small, so it is filtered whole and then cut
 * into pages; that keeps pages full when a branch does not sell everything.
 * With a branch, what it has comes first.
 */
export async function listShopProducts(req: Request, res: Response) {
  const branchId = await readBranch(req);
  if (branchId === undefined) {
    refuseBranch(res);
    return;
  }
  const { category, roast } = req.query;
  let docs = await catalogue(
    branchId,
    andFilters(
      oneOf(PRODUCT_CATEGORIES, category) ? { category } : null,
      oneOf(ROAST_LEVELS, roast) ? { roast } : null,
      searchFilter(req.query.search, ['name', 'origin', 'tasteNotes'])
    )
  );
  if (branchId) {
    if (req.query.inStock === 'true') docs = docs.filter((p) => p.inStock);
    docs = [...docs.filter((p) => p.inStock), ...docs.filter((p) => !p.inStock)];
  }

  const q = readPageQuery(req);
  const totalDocs = docs.length;
  const limit = q.all ? Math.max(totalDocs, 1) : q.limit;
  const totalPages = Math.max(1, Math.ceil(totalDocs / limit));
  const page = q.all ? 1 : q.page;
  res.json({
    docs: docs.slice((page - 1) * limit, page * limit),
    page,
    limit,
    totalDocs,
    totalPages,
    hasPrevPage: page > 1,
    hasNextPage: page < totalPages,
  });
}

/** `GET /shop/products/:id?branchId=` */
export async function getShopProduct(req: Request, res: Response) {
  const branchId = await readBranch(req);
  if (branchId === undefined) {
    refuseBranch(res);
    return;
  }
  const [product] = await catalogue(branchId, { id: req.params.id });
  if (!product) {
    res.status(404).json({ error: 'Product not found' });
    return;
  }
  res.json(product);
}

/**
 * `GET /shop/products/:id/branches` — the branches that have it now, for "Where
 * is it in stock?". Each lists the variants it has, at its prices.
 */
export async function shopProductBranches(req: Request, res: Response) {
  const product = await Product.findOne({ id: req.params.id, ...LIVE }, FIELDS).lean<Raw>();
  if (!product) {
    res.status(404).json({ error: 'Product not found' });
    return;
  }
  const [branches, rows] = await Promise.all([
    Branch.find(APP_VISIBLE_BRANCH, { _id: 0, id: 1, name: 1, address: 1, lat: 1, lng: 1, isOpen: 1, opensAt: 1, closesAt: 1, logoUrl: 1 }).sort({ name: 1 }).lean(),
    BranchStock.find({ productId: product.id }, { _id: 0 }).lean<StockRow[]>(),
  ]);
  const docs = [];
  for (const b of branches) {
    const stock = new Map(rows.filter((r) => r.branchId === b.id).map((r) => [stockKey(r.productId, r.variantId), r]));
    const view = appProduct(product, stock);
    const have = view?.variants.filter((v) => v.inStock) ?? [];
    if (have.length) docs.push({ ...b, variants: have.map(({ inStock: _i, ...v }) => v) });
  }
  res.json({ docs });
}
