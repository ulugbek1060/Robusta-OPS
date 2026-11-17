import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';
import { Cart, GUEST_CART_TTL_MS, type CartDoc } from '../models/Cart.js';
import { MenuItem } from '../models/MenuItem.js';
import type { Shopper } from '../middleware/customerSession.js';
import { roundSum } from '../lib/money.js';
import { chooseSize, priceIn, sizeView, type SizeId } from '../lib/sizes.js';
import { itemsAt } from '../lib/branchMenu.js';
import { prepEstimateMinutes } from '../lib/pickup.js';
import { APP_VISIBLE_BRANCH } from '../lib/branchVisibility.js';

const MAX_LINES = 50;
const MAX_QTY = 99;

export interface PricedLine {
  /** Stable while the line exists: the item and its size. */
  lineId: string;
  menuItemId: string;
  name: string;
  sizeId: SizeId | null;
  size: ReturnType<typeof sizeView> | null;
  price: number;
  qty: number;
  lineTotal: number;
  imageUrl: string;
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
  removed: { menuItemId: string; name: string | null; reason: 'not_found' | 'unavailable' | 'not_at_branch' }[];
  /** Lines whose chosen size was switched off; they are now in the default size. */
  adjusted: { lineId: string; menuItemId: string; reason: 'size_removed' }[];
  /** Minutes to make the cart's items (lib/pickup.ts) — the app's "ready at" for "Now". */
  prepMinutes: number;
}

/** One stored cart line. */
export interface StoredLine {
  menuItemId: string;
  qty: number;
  sizeId?: string | null;
}

export function lineKey(menuItemId: string, sizeId: string | null | undefined): string {
  return sizeId ? `${menuItemId}~${sizeId}` : menuItemId;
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

  // Priced as the cart's branch sells each item; with no branch yet, as the chain does.
  const items = await itemsAt(branchId, await MenuItem.find({ id: { $in: cart.lines.map((l) => l.menuItemId) } }).lean());
  const byId = new Map(items.map((i) => [i.id, i]));

  // Keyed by item + size: a line that fell back to the default size joins the
  // line already in that size rather than showing twice.
  const lines = new Map<string, PricedLine>();
  const removed: CartView['removed'] = [];
  const adjusted: CartView['adjusted'] = [];
  for (const line of cart.lines) {
    const item = byId.get(line.menuItemId);
    if (!item) {
      removed.push({ menuItemId: line.menuItemId, name: null, reason: 'not_found' });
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
  const priced = [...lines.values()];
  return {
    branchId,
    branch: await activeBranch(branchId),
    lines: priced,
    total: roundSum(priced.reduce((a, l) => a + l.lineTotal, 0)),
    removed,
    adjusted,
    prepMinutes: prepEstimateMinutes(priced.map((l) => byId.get(l.menuItemId) ?? {})),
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
  for (const raw of body.lines) {
    const line = (raw ?? {}) as { menuItemId?: unknown; qty?: unknown; sizeId?: unknown };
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
