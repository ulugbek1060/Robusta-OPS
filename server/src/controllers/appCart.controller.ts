import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';
import { Cart, GUEST_CART_TTL_MS, type CartDoc } from '../models/Cart.js';
import { MenuItem } from '../models/MenuItem.js';
import type { Shopper } from '../middleware/customerSession.js';
import { roundSum } from '../lib/money.js';
import { chooseSize, priceIn, sizeView, type SizeId } from '../lib/sizes.js';
import { itemsAt } from '../lib/branchMenu.js';
import { prepEstimateMinutes } from '../lib/pickup.js';
import { PICKUP } from '../config/orders.js';
import { APP_VISIBLE_BRANCH } from '../lib/branchVisibility.js';
import { Product } from '../models/Product.js';
import { GRIND_EXTRA_MINUTES, type GrindId } from '../lib/grind.js';
import { chooseGrind, freeOf, grindLine, loadStock, onSale, priceAt, stockKey, type StockRow } from '../lib/stock.js';

const MAX_LINES = 50;
const MAX_QTY = 99;
/** Shelf products: at most this many of one variant per order (RISKS.md 6.1). */
export const MAX_PRODUCT_QTY = 10;

export interface PricedLine {
  /** Stable while the line exists: the item and its size (or product, variant and grind). */
  lineId: string;
  /** 'product' for a shelf product (docs/products.md). */
  kind: 'menu' | 'product';
  /** The menu item — or, on a product line, the product id again, for older apps. */
  menuItemId: string;
  name: string;
  sizeId: SizeId | null;
  size: ReturnType<typeof sizeView> | null;
  price: number;
  qty: number;
  lineTotal: number;
  imageUrl: string;
  /** Product lines only. */
  productId?: string;
  variantId?: string;
  variant?: { id: string; label: string; weightG?: number };
  grind?: { id: GrindId; label: string } | null;
}

/** The branch the cart is for, as the cart screen shows it. */
export interface CartBranch {
  id: string;
  name: string;
  address: string;
  opensAt: string;
  closesAt: string;
  isOpen: boolean;
  logoUrl?: string;
}

export interface CartView {
  branchId: string | null;
  /** Null when no branch is chosen yet, or the chosen one was archived. */
  branch: CartBranch | null;
  lines: PricedLine[];
  total: number;
  /** Lines that could not be priced — gone from the menu, or switched off. */
  /** `not_at_branch`: on the menu, but the cart's branch does not sell it. */
  /** `out_of_stock`: a shelf product the branch has none of right now. */
  removed: { menuItemId: string; name: string | null; reason: 'not_found' | 'unavailable' | 'not_at_branch' | 'out_of_stock'; kind?: 'product'; productId?: string; variantId?: string }[];
  /**
   * Lines whose chosen size was switched off (now in the default size), and
   * product lines cut down to what the branch has (`qty_limited`).
   */
  adjusted: { lineId: string; menuItemId: string; reason: 'size_removed' | 'qty_limited'; qty?: number }[];
  /** Minutes to make the cart's items (lib/pickup.ts) — the app's "ready at" for "Now". */
  prepMinutes: number;
}

/** One stored cart line. */
export interface StoredLine {
  kind?: 'menu' | 'product' | null;
  menuItemId?: string | null;
  qty: number;
  sizeId?: string | null;
  productId?: string | null;
  variantId?: string | null;
  grind?: string | null;
}

export function lineKey(menuItemId: string, sizeId: string | null | undefined): string {
  return sizeId ? `${menuItemId}~${sizeId}` : menuItemId;
}

/** A product line's key: product, variant and grind. The `p:` prefix keeps it apart from menu ids. */
export function productLineKey(productId: string, variantId: string, grind: string | null | undefined): string {
  return `p:${productId}~${variantId}${grind ? `~${grind}` : ''}`;
}

const isProductLine = (l: StoredLine) => l.kind === 'product';

/** A priced line as it is stored again (after a size or quantity was adjusted). */
export function storedFrom(l: PricedLine): StoredLine {
  if (l.kind === 'product') return { kind: 'product', productId: l.productId, variantId: l.variantId, qty: l.qty, ...(l.grind ? { grind: l.grind.id } : {}) };
  return { menuItemId: l.menuItemId, qty: l.qty, ...(l.sizeId ? { sizeId: l.sizeId } : {}) };
}

/**
 * Prices the cart's product lines at its branch (or at chain prices with no
 * branch yet, when stock is not checked). Two lines of one variant share the
 * shelf, so what is left is counted down line by line.
 */
async function priceProducts(branchId: string | null, stored: StoredLine[], removed: CartView['removed'], adjusted: CartView['adjusted']) {
  const out = new Map<string, PricedLine>();
  if (stored.length === 0) return { lines: out, grinding: false };
  const ids = [...new Set(stored.map((l) => l.productId!))];
  const products = new Map((await Product.find({ id: { $in: ids } }, { _id: 0 }).lean()).map((p) => [p.id, p]));
  const stock: Map<string, StockRow> | null = branchId ? await loadStock(branchId, ids) : null;
  const left = new Map<string, number>();
  let grinding = false;

  for (const line of stored) {
    const product = products.get(line.productId!);
    const variant = product?.variants.find((v) => v.id === line.variantId);
    const base = { kind: 'product' as const, productId: line.productId!, variantId: line.variantId ?? undefined, menuItemId: line.productId! };
    if (!product || !variant) {
      removed.push({ ...base, name: product?.name ?? null, reason: 'not_found' });
      continue;
    }
    const key = stockKey(product.id, variant.id);
    const row = stock?.get(key) ?? null;
    if (!onSale(product, variant, row)) {
      removed.push({ ...base, name: product.name, reason: row?.listed === false ? 'not_at_branch' : 'unavailable' });
      continue;
    }
    const grind = chooseGrind(product, line.grind);
    const grindId = grind.ok ? grind.grind : null;
    const lineId = productLineKey(product.id, variant.id, grindId);
    const already = out.get(lineId)?.qty ?? 0;
    let take = Math.min(line.qty, MAX_PRODUCT_QTY - already);

    if (stock) {
      const free = left.has(key) ? left.get(key)! : freeOf(row);
      if (free <= 0 && already === 0) {
        removed.push({ ...base, name: product.name, reason: 'out_of_stock' });
        continue;
      }
      if (take > free) {
        take = free;
        adjusted.push({ lineId, menuItemId: product.id, reason: 'qty_limited', qty: already + take });
      }
      left.set(key, free - take);
    }
    const qty = already + Math.max(0, take);
    if (grindId && grindId !== 'whole') grinding = true;

    const price = priceAt(variant, row);
    out.set(lineId, {
      lineId,
      kind: 'product',
      menuItemId: product.id,
      productId: product.id,
      variantId: variant.id,
      variant: { id: variant.id, label: variant.label, ...(variant.weightG ? { weightG: variant.weightG } : {}) },
      grind: grindId ? grindLine(grindId) : null,
      name: product.name,
      sizeId: null,
      size: null,
      price,
      qty,
      lineTotal: roundSum(price * qty),
      imageUrl: product.imageUrls?.[0] ?? '',
    });
  }
  return { lines: out, grinding };
}

/** The cart's branch as the cart screen shows it, or null if it is archived, inactive or gone. */
async function activeBranch(id: string | null | undefined): Promise<CartBranch | null> {
  if (!id) return null;
  return Branch.findOne(
    { id, ...APP_VISIBLE_BRANCH },
    { _id: 0, id: 1, name: 1, address: 1, opensAt: 1, closesAt: 1, isOpen: 1, logoUrl: 1 }
  ).lean<CartBranch>();
}

/**
 * Prices a cart from the live menu. The client never supplies a price, so there
 * is nothing to trust: names, prices and availability are all read here.
 * Stored lines are left alone — an item that comes back on the menu returns to
 * the cart by itself.
 */
export async function cartView(cart: Pick<CartDoc, 'branchId' | 'lines'> | null): Promise<CartView> {
  const branchId = cart?.branchId ?? null;
  if (!cart || cart.lines.length === 0) return { branchId, branch: null, lines: [], total: 0, removed: [], adjusted: [], prepMinutes: prepEstimateMinutes([]) };

  const menuLines = (cart.lines as StoredLine[]).filter((l) => !isProductLine(l) && l.menuItemId);
  const productLines = (cart.lines as StoredLine[]).filter((l) => isProductLine(l) && l.productId);

  // Priced as the cart's branch sells each item; with no branch yet, as the chain does.
  const items = await itemsAt(branchId, await MenuItem.find({ id: { $in: menuLines.map((l) => l.menuItemId!) } }).lean());
  const byId = new Map(items.map((i) => [i.id, i]));

  // Keyed by item + size: a line that fell back to the default size joins the
  // line already in that size rather than showing twice.
  const lines = new Map<string, PricedLine>();
  const removed: CartView['removed'] = [];
  const adjusted: CartView['adjusted'] = [];
  for (const line of menuLines) {
    const item = byId.get(line.menuItemId!);
    if (!item) {
      removed.push({ menuItemId: line.menuItemId!, name: null, reason: 'not_found' });
      continue;
    }
    if (!item.available || item.archived) {
      removed.push({ menuItemId: item.id, name: item.name, reason: 'unavailable' });
      continue;
    }
    if (!item.listed) {
      removed.push({ menuItemId: item.id, name: item.name, reason: 'not_at_branch' });
      continue;
    }
    let choice = chooseSize(item, line.sizeId);
    if (!choice.ok) {
      // The chosen size was switched off since: the default size stands in, and the customer is told.
      choice = chooseSize(item, undefined);
      adjusted.push({ lineId: lineKey(item.id, line.sizeId), menuItemId: item.id, reason: 'size_removed' });
    }
    const size = choice.ok ? choice.size : null;
    const key = lineKey(item.id, size?.id);
    const price = priceIn(item, size);
    const prev = lines.get(key);
    const qty = Math.min(99, (prev?.qty ?? 0) + line.qty);
    lines.set(key, {
      lineId: key,
      kind: 'menu',
      menuItemId: item.id,
      name: item.name,
      sizeId: size?.id ?? null,
      size: size ? sizeView(size) : null,
      price,
      qty,
      lineTotal: roundSum(price * qty),
      imageUrl: item.imageUrl,
    });
  }
  const products = await priceProducts(branchId, productLines, removed, adjusted);
  const drinks = [...lines.values()];
  const priced = [...drinks, ...products.lines.values()];
  // Drinks set the pace; shelf goods alone are quick, plus a moment to grind.
  let prepMinutes = drinks.length ? prepEstimateMinutes(drinks.map((l) => byId.get(l.menuItemId) ?? {})) : PICKUP.minPrepMinutes;
  if (products.grinding) prepMinutes = Math.max(prepMinutes, PICKUP.minPrepMinutes + GRIND_EXTRA_MINUTES);
  return {
    branchId,
    branch: await activeBranch(branchId),
    lines: priced,
    total: roundSum(priced.reduce((a, l) => a + l.lineTotal, 0)),
    removed,
    adjusted,
    prepMinutes,
  };
}

/** Fields every cart write sets: the edit time, and a guest cart's expiry pushed out again. */
function touched(shopper: Shopper) {
  return {
    updatedAt: new Date(),
    // A guest cart expires if abandoned; a customer's never does.
    ...(shopper.kind === 'guest' ? { expiresAt: new Date(Date.now() + GUEST_CART_TTL_MS) } : {}),
  };
}

function refuseBranch(res: Response) {
  res.status(400).json({ error: 'Choose a branch that exists.', code: 'BRANCH_NOT_FOUND' });
}

export async function getCart(req: Request, res: Response) {
  const cart = await Cart.findOne({ customerId: (req.shopper as Shopper).id }).lean();
  res.json(await cartView(cart));
}

/**
 * Replaces the cart's lines. Only ids, sizes and quantities are read from the
 * body; repeated lines of one item in one size are merged. An empty `lines` list empties the cart. `branchId`
 * is optional: when given it also sets the branch, otherwise the branch already
 * chosen (or none) is kept — see `setCartBranch`.
 */
export async function putCart(req: Request, res: Response) {
  const shopper = req.shopper as Shopper;
  const customerId = shopper.id;
  const body = (req.body ?? {}) as { branchId?: unknown; lines?: unknown };

  if (!Array.isArray(body.lines)) {
    res.status(400).json({ error: 'lines must be a list of { menuItemId, qty }.' });
    return;
  }
  if (body.lines.length === 0) {
    await Cart.deleteOne({ customerId });
    res.json(await cartView(null));
    return;
  }

  let branchId: string | undefined;
  if (body.branchId !== undefined && body.branchId !== null) {
    if (typeof body.branchId !== 'string' || !(await activeBranch(body.branchId))) {
      refuseBranch(res);
      return;
    }
    branchId = body.branchId;
  }

  const parsed: { menuItemId: string; qty: number; sizeId: unknown }[] = [];
  const parsedProducts: { productId: string; variantId: string; grind: unknown; qty: number; lineIndex: number }[] = [];
  for (const [lineIndex, raw] of body.lines.entries()) {
    const line = (raw ?? {}) as { kind?: unknown; menuItemId?: unknown; qty?: unknown; sizeId?: unknown; productId?: unknown; variantId?: unknown; grind?: unknown };
    if (line.kind === 'product') {
      if (typeof line.productId !== 'string' || !line.productId || typeof line.variantId !== 'string' || !line.variantId) {
        res.status(400).json({ error: 'Every product line needs a productId and a variantId.' });
        return;
      }
      if (typeof line.qty !== 'number' || !Number.isInteger(line.qty) || line.qty < 1 || line.qty > MAX_PRODUCT_QTY) {
        res.status(400).json({ error: `At most ${MAX_PRODUCT_QTY} of one product.`, code: 'QTY_LIMIT' });
        return;
      }
      parsedProducts.push({ productId: line.productId, variantId: line.variantId, grind: line.grind, qty: line.qty, lineIndex });
      continue;
    }
    if (typeof line.menuItemId !== 'string' || !line.menuItemId) {
      res.status(400).json({ error: 'Every line needs a menuItemId.' });
      return;
    }
    if (typeof line.qty !== 'number' || !Number.isInteger(line.qty) || line.qty < 1 || line.qty > MAX_QTY) {
      res.status(400).json({ error: `qty must be a whole number from 1 to ${MAX_QTY}.` });
      return;
    }
    parsed.push({ menuItemId: line.menuItemId, qty: line.qty, sizeId: line.sizeId });
  }

  // Ids that were never on the menu are a client bug, so they are refused here.
  // Items that exist but are sold out are accepted and reported in `removed`.
  // Sizes are checked as the cart's branch sells them (the one sent, else the one kept).
  const pricedAt = branchId ?? (await Cart.findOne({ customerId }, { branchId: 1 }).lean())?.branchId ?? null;
  const ids = [...new Set(parsed.map((l) => l.menuItemId))];
  const items = await itemsAt(pricedAt, await MenuItem.find({ id: { $in: ids } }, { id: 1, price: 1, sizes: 1, branchId: 1 }).lean());
  const byId = new Map(items.map((i) => [i.id, i]));
  const unknown = ids.filter((id) => !byId.has(id));
  if (unknown.length > 0) {
    res.status(400).json({ error: `Unknown menu item: ${unknown.join(', ')}.` });
    return;
  }

  // Lines of the same item in the same size are merged; other sizes stay separate.
  const merged = new Map<string, StoredLine>();
  for (const [lineIndex, line] of parsed.entries()) {
    const choice = chooseSize(byId.get(line.menuItemId)!, line.sizeId);
    if (!choice.ok) {
      res.status(400).json({ error: 'That size is not available for this item.', code: 'INVALID_SIZE', lineIndex });
      return;
    }
    const sizeId = choice.size?.id;
    const key = lineKey(line.menuItemId, sizeId);
    const qty = (merged.get(key)?.qty ?? 0) + line.qty;
    if (qty > MAX_QTY) {
      res.status(400).json({ error: `At most ${MAX_QTY} of one item.` });
      return;
    }
    merged.set(key, { menuItemId: line.menuItemId, qty, ...(sizeId ? { sizeId } : {}) });
  }

  // Shelf products: the product and variant must exist and the grind be one it
  // offers. Whether the branch has them is reported by the cart view, not refused.
  if (parsedProducts.length) {
    const products = new Map(
      (await Product.find({ id: { $in: [...new Set(parsedProducts.map((l) => l.productId))] } }, { _id: 0, id: 1, variants: 1, grindOptions: 1 }).lean()).map((p) => [p.id, p])
    );
    for (const line of parsedProducts) {
      const product = products.get(line.productId);
      if (!product || !product.variants.some((v) => v.id === line.variantId)) {
        res.status(400).json({ error: `Unknown product: ${line.productId}.`, code: 'PRODUCT_NOT_FOUND', lineIndex: line.lineIndex });
        return;
      }
      const grind = chooseGrind(product, line.grind);
      if (!grind.ok) {
        res.status(400).json({ error: 'That grind is not offered for this product.', code: 'GRIND_NOT_ALLOWED', lineIndex: line.lineIndex });
        return;
      }
      const key = productLineKey(line.productId, line.variantId, grind.grind);
      const qty = (merged.get(key)?.qty ?? 0) + line.qty;
      if (qty > MAX_PRODUCT_QTY) {
        res.status(400).json({ error: `At most ${MAX_PRODUCT_QTY} of one product.`, code: 'QTY_LIMIT' });
        return;
      }
      merged.set(key, { kind: 'product', productId: line.productId, variantId: line.variantId, qty, ...(grind.grind ? { grind: grind.grind } : {}) });
    }
  }
  if (merged.size > MAX_LINES) {
    res.status(400).json({ error: `At most ${MAX_LINES} different items.` });
    return;
  }

  const cart = await Cart.findOneAndUpdate(
    { customerId },
    {
      $set: {
        ...(branchId ? { branchId } : {}),
        lines: [...merged.values()],
        ...touched(shopper),
      },
    },
    { upsert: true, new: true, lean: true }
  );
  res.json(await cartView(cart));
}

/**
 * Chooses which branch prepares the order, from the cart screen. Only the
 * branch changes; the lines stay. A closed branch can be chosen (the cart
 * shows `branch.isOpen`), but the order is refused until it opens.
 */
export async function setCartBranch(req: Request, res: Response) {
  const shopper = req.shopper as Shopper;
  const branchId = (req.body as { branchId?: unknown } | undefined)?.branchId;
  if (typeof branchId !== 'string' || !(await activeBranch(branchId))) {
    refuseBranch(res);
    return;
  }

  const cart = await Cart.findOneAndUpdate(
    { customerId: shopper.id, 'lines.0': { $exists: true } },
    { $set: { branchId, ...touched(shopper) } },
    { new: true, lean: true }
  );
  if (!cart) {
    res.status(400).json({ error: 'Your cart is empty.', code: 'CART_EMPTY' });
    return;
  }
  res.json(await cartView(cart));
}

export async function clearCart(req: Request, res: Response) {
  await Cart.deleteOne({ customerId: (req.shopper as Shopper).id });
  res.json(await cartView(null));
}
