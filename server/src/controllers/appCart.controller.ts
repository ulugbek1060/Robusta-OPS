import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';
import { Cart, type CartDoc } from '../models/Cart.js';
import { MenuItem } from '../models/MenuItem.js';
import type { Shopper } from '../middleware/customerSession.js';

const MAX_LINES = 50;
const MAX_QTY = 99;
/** How long an untouched guest cart is kept; every edit pushes it out again. */
export const GUEST_CART_TTL_MS = 30 * 24 * 60 * 60 * 1000;

export interface PricedLine {
  menuItemId: string;
  name: string;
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
}

export interface CartView {
  branchId: string | null;
  /** Null when no branch is chosen yet, or the chosen one was archived. */
  branch: CartBranch | null;
  lines: PricedLine[];
  total: number;
  /** Lines that could not be priced — gone from the menu, or switched off. */
  removed: { menuItemId: string; name: string | null; reason: 'not_found' | 'unavailable' }[];
}

export function round2(n: number): number {
  return Math.round(n * 100) / 100;
}

/**
 * Prices a cart from the live menu. The client never supplies a price, so there
 * is nothing to trust: names, prices and availability are all read here.
 * Stored lines are left alone — an item that comes back on the menu returns to
 * the cart by itself.
 */
async function activeBranch(id: string | null | undefined): Promise<CartBranch | null> {
  if (!id) return null;
  return Branch.findOne(
    { id, archived: { $ne: true } },
    { _id: 0, id: 1, name: 1, address: 1, opensAt: 1, closesAt: 1, isOpen: 1 }
  ).lean<CartBranch>();
}

export async function cartView(cart: Pick<CartDoc, 'branchId' | 'lines'> | null): Promise<CartView> {
  const branchId = cart?.branchId ?? null;
  if (!cart || cart.lines.length === 0) return { branchId, branch: null, lines: [], total: 0, removed: [] };

  const items = await MenuItem.find({ id: { $in: cart.lines.map((l) => l.menuItemId) } }).lean();
  const byId = new Map(items.map((i) => [i.id, i]));

  const lines: PricedLine[] = [];
  const removed: CartView['removed'] = [];
  for (const line of cart.lines) {
    const item = byId.get(line.menuItemId);
    if (!item) {
      removed.push({ menuItemId: line.menuItemId, name: null, reason: 'not_found' });
    } else if (!item.available || item.archived) {
      removed.push({ menuItemId: item.id, name: item.name, reason: 'unavailable' });
    } else {
      lines.push({
        menuItemId: item.id,
        name: item.name,
        price: item.price,
        qty: line.qty,
        lineTotal: round2(item.price * line.qty),
        imageUrl: item.imageUrl,
      });
    }
  }
  return {
    branchId,
    branch: await activeBranch(branchId),
    lines,
    total: round2(lines.reduce((a, l) => a + l.lineTotal, 0)),
    removed,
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
 * Replaces the cart's lines. Only ids and quantities are read from the body;
 * repeated ids are merged. An empty `lines` list empties the cart. `branchId`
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

  const merged = new Map<string, number>();
  for (const raw of body.lines) {
    const line = (raw ?? {}) as { menuItemId?: unknown; qty?: unknown };
    if (typeof line.menuItemId !== 'string' || !line.menuItemId) {
      res.status(400).json({ error: 'Every line needs a menuItemId.' });
      return;
    }
    if (typeof line.qty !== 'number' || !Number.isInteger(line.qty) || line.qty < 1 || line.qty > MAX_QTY) {
      res.status(400).json({ error: `qty must be a whole number from 1 to ${MAX_QTY}.` });
      return;
    }
    const qty = (merged.get(line.menuItemId) ?? 0) + line.qty;
    if (qty > MAX_QTY) {
      res.status(400).json({ error: `At most ${MAX_QTY} of one item.` });
      return;
    }
    merged.set(line.menuItemId, qty);
  }
  if (merged.size > MAX_LINES) {
    res.status(400).json({ error: `At most ${MAX_LINES} different items.` });
    return;
  }

  // Ids that were never on the menu are a client bug, so they are refused here.
  // Items that exist but are sold out are accepted and reported in `removed`.
  const known = new Set((await MenuItem.find({ id: { $in: [...merged.keys()] } }, { id: 1 }).lean()).map((i) => i.id));
  const unknown = [...merged.keys()].filter((id) => !known.has(id));
  if (unknown.length > 0) {
    res.status(400).json({ error: `Unknown menu item: ${unknown.join(', ')}.` });
    return;
  }

  const cart = await Cart.findOneAndUpdate(
    { customerId },
    {
      $set: {
        ...(branchId ? { branchId } : {}),
        lines: [...merged].map(([menuItemId, qty]) => ({ menuItemId, qty })),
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
