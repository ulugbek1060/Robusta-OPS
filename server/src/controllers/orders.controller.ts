import type { Request, Response } from 'express';
import { MenuItem } from '../models/MenuItem.js';
import { Order, ORDER_STATUSES } from '../models/Order.js';
import { CHANNELS } from '../config/orders.js';
import { earnForOrder } from '../lib/points.js';
import { findOrCreateCustomer } from './customers.controller.js';
import { branchFilter } from '../middleware/session.js';
import { andFilters, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';
import { notifyOrderStatus } from '../lib/push.js';
import { publishOrder } from '../lib/orderEvents.js';
import { nextTicketId } from '../lib/ticketIds.js';
import { afterRejected, isExpired } from '../lib/orderAcceptance.js';
import { roundSum } from '../lib/money.js';
import { oneOf, queryDate } from '../lib/parse.js';
import { chooseSize, priceIn, sizeView } from '../lib/sizes.js';
import { itemsAt } from '../lib/branchMenu.js';
import { DAY_MS, daysBeforeNow } from '../lib/time.js';
import { Product } from '../models/Product.js';
import { chooseGrind, consume, giveBack, grindLine, loadStock, needsOf, onSale, priceAt, release, reserve, stockKey, type Need, type Shortage } from '../lib/stock.js';
import { actorOf } from './stock.controller.js';

interface CreateOrderLine {
  /** 'product' for a shelf product (docs/products.md); absent = a menu item. */
  kind?: string;
  menuItemId?: string;
  qty: number;
  /** 's' | 'm' | 'l'; left out, the item's default size. */
  sizeId?: string;
  productId?: string;
  variantId?: string;
  grind?: string;
}

/** The 409 for goods the shelf does not have, naming what is short. */
function outOfStock(res: Response, result: Shortage) {
  const short = result.ok ? null : result.short;
  res.status(409).json({
    error: short ? `Not enough ${short.productName ?? 'stock'}${short.variantLabel ? ` (${short.variantLabel})` : ''}: ${short.free} left.` : 'Not enough stock.',
    code: 'OUT_OF_STOCK',
    short,
  });
}

/**
 * The `placedAt` filter. An explicit day range — `?from=2026-08-01&to=2026-08-31`
 * — takes over from `?days` when either bound is given. `to` runs through the
 * end of that day, so a single-day filter (from === to) still matches
 * everything placed on it.
 */
function placedFilter(req: Request): Record<string, unknown> | null {
  const from = queryDate(req.query.from);
  const to = queryDate(req.query.to);
  if (from || to) {
    const range: Record<string, Date> = {};
    if (from) range.$gte = from;
    if (to) range.$lte = new Date(to.getTime() + DAY_MS - 1);
    return { placedAt: range };
  }

  const days = Number(req.query.days);
  return Number.isFinite(days) && days > 0 ? { placedAt: { $gte: daysBeforeNow(days) } } : null;
}

/** Tickets still on the board: waiting to be accepted, being made, or on the pass. */
const OPEN_STATUSES = ['pending', 'new', 'ready'];

/**
 * `?live=<ISO time>` narrows the list to what the Live orders board needs: every
 * open ticket, whenever it was placed, plus anything placed or completed since
 * that time (the client sends its own local midnight, for "today" figures).
 * Without it, `?all=true` would hand over the branch's entire history.
 */
function liveFilter(req: Request): Record<string, unknown> | null {
  if (typeof req.query.live !== 'string') return null;
  const since = new Date(req.query.live);
  if (Number.isNaN(since.getTime())) return { status: { $in: OPEN_STATUSES } };
  return { $or: [{ status: { $in: OPEN_STATUSES } }, { placedAt: { $gte: since } }, { completedAt: { $gte: since } }] };
}

/**
 * Orders for this branch, newest first, one page at a time. The Live orders
 * board asks for `?all=true&live=…` — the whole open queue, not a page of it.
 */
export async function listOrders(req: Request, res: Response) {
  const { status, channel } = req.query;
  const filter = andFilters(
    branchFilter(req),
    liveFilter(req),
    oneOf(ORDER_STATUSES, status) ? { status } : null,
    oneOf(CHANNELS, channel) ? { channel } : null,
    placedFilter(req),
    searchFilter(req.query.q, ['id', 'customerName', 'customerPhone'])
  );
  res.json(await paginate(Order, filter, readPageQuery(req), { sort: { placedAt: -1, _id: -1 } }));
}

export async function getOrder(req: Request, res: Response) {
  const order = await Order.findOne({ id: req.params.id, ...branchFilter(req) }, { _id: 0 }).lean();
  if (!order) {
    res.status(404).json({ error: 'Order not found' });
    return;
  }
  res.json(order);
}

/** A counter order — the only way a new ticket gets created in this CRM. */
export async function createOrder(req: Request, res: Response) {
  const branchId = req.branchId as string;
  const body = req.body as {
    channel?: string;
    customerName?: string;
    customerPhone?: string;
    note?: string;
    lines?: CreateOrderLine[];
  };

  const channel = oneOf(CHANNELS, body.channel) ? body.channel : 'counter';
  const customerName = body.customerName?.trim() || 'Walk-in';
  const customerPhone = body.customerPhone?.trim() || '';

  if (!Array.isArray(body.lines) || body.lines.length === 0) {
    res.status(400).json({ error: 'Add at least one item to the ticket.' });
    return;
  }

  const menuLines = body.lines.filter((l) => l?.kind !== 'product');
  const productLines = body.lines.filter((l) => l?.kind === 'product');

  // The chain catalogue as this branch sells it: its own prices, and only
  // what it stocks (lib/branchMenu.ts).
  const ids = menuLines.map((l) => l.menuItemId).filter((id): id is string => typeof id === 'string');
  const items = await itemsAt(branchId, await MenuItem.find({ id: { $in: ids } }).lean());
  const byId = new Map(items.map((i) => [i.id, i]));

  const lines: Record<string, unknown>[] = [];
  for (const line of menuLines) {
    const item = byId.get(line.menuItemId ?? '');
    const qty = Math.max(1, Math.floor(Number(line.qty) || 1));
    if (!item) continue;
    if (!item.listed) {
      res.status(400).json({ error: `${item.name} is not sold at this branch.`, code: 'NOT_AT_BRANCH' });
      return;
    }
    const choice = chooseSize(item, line.sizeId);
    if (!choice.ok) {
      res.status(400).json({ error: `${item.name}: that size is switched off.`, code: 'INVALID_SIZE' });
      return;
    }
    const size = choice.size;
    lines.push({ menuItemId: item.id, name: item.name, qty, price: priceIn(item, size), ...(size ? { size: sizeView(size) } : {}) });
  }

  // Shelf products, sold off this branch's shelf at its price.
  const needs: Need[] = [];
  if (productLines.length) {
    const pids = [...new Set(productLines.map((l) => String(l.productId ?? '')))];
    const products = new Map((await Product.find({ id: { $in: pids } }, { _id: 0 }).lean()).map((p) => [p.id, p]));
    const stock = await loadStock(branchId, pids);
    for (const line of productLines) {
      const product = products.get(String(line.productId ?? ''));
      const variant = product?.variants.find((v) => v.id === line.variantId);
      if (!product || !variant) continue;
      const row = stock.get(stockKey(product.id, variant.id));
      if (!onSale(product, variant, row)) {
        res.status(400).json({ error: `${product.name} is not sold at this branch.`, code: 'NOT_AT_BRANCH' });
        return;
      }
      const grind = chooseGrind(product, line.grind);
      if (!grind.ok) {
        res.status(400).json({ error: 'That grind is not offered for this product.', code: 'GRIND_NOT_ALLOWED' });
        return;
      }
      const qty = Math.min(99, Math.max(1, Math.floor(Number(line.qty) || 1)));
      lines.push({
        kind: 'product',
        menuItemId: product.id,
        productId: product.id,
        name: product.name,
        qty,
        price: priceAt(variant, row),
        variant: { id: variant.id, label: variant.label, ...(variant.weightG ? { weightG: variant.weightG } : {}) },
        ...(grind.grind ? { grind: grindLine(grind.grind) } : {}),
      });
      needs.push({ productId: product.id, variantId: variant.id, qty, productName: product.name, variantLabel: variant.label, unitPrice: priceAt(variant, row) });
    }
  }

  if (lines.length === 0) {
    res.status(400).json({ error: 'None of the selected items could be found.' });
    return;
  }

  const total = roundSum(lines.reduce((a, l) => a + (l.price as number) * (l.qty as number), 0));

  const customer = customerPhone ? await findOrCreateCustomer(branchId, customerName, customerPhone) : null;

  // Ticket numbers run across the whole chain, so #1043 is one ticket
  // company-wide rather than one per filial.
  const id = await nextTicketId();

  // A counter sale takes the goods off the shelf there and then.
  if (needs.length) {
    const taken = await consume(branchId, needs, { fromHold: false, orderId: id, actor: actorOf(req), channel });
    if (!taken.ok) {
      outOfStock(res, taken);
      return;
    }
  }

  const order = await Order.create({
    id,
    branchId,
    channel,
    customerId: customer?.id,
    customerName: customer?.name || customerName,
    customerPhone,
    note: body.note?.trim() || '',
    status: 'new',
    lines,
    total,
    ...(needs.length ? { stock: 'consumed' } : {}),
  }).catch(async (err) => {
    if (needs.length) await giveBack(branchId, needs, { orderId: id, actor: actorOf(req), channel });
    throw err;
  });

  publishOrder(order.toObject());
  res.status(201).json(order);
}

const STATUS_RANK: Record<string, number> = { pending: 0, new: 1, ready: 2, completed: 3 };

const EXPIRED = { error: 'This order timed out and was not accepted.', code: 'ORDER_EXPIRED' };

/**
 * Tickets move forward, or to cancelled. Moving backwards is refused, and a
 * cancelled ticket cannot be reopened — the same rule amper uses for orders,
 * scaled down: no delivery step, no payment-method capture. A pending app
 * ticket must be accepted (→ new) or declined (→ cancelled) before anything else.
 */
function checkTransition(from: string, to: string): { ok: boolean; noop?: boolean; error?: string } {
  if (from === to) return { ok: true, noop: true };
  if (from === 'cancelled') return { ok: false, error: 'A cancelled ticket cannot be reopened.' };
  if (from === 'completed') return { ok: false, error: 'A completed ticket is closed.' };
  if (to === 'cancelled') return { ok: true };
  if (from === 'pending' && to !== 'new') return { ok: false, error: 'Accept the order first.' };
  if (STATUS_RANK[to] < STATUS_RANK[from]) return { ok: false, error: `A ticket cannot go back from ${from} to ${to}.` };
  return { ok: true };
}

/**
 * Moves a ticket along. On a pending app ticket, `new` accepts it and
 * `cancelled` declines it; once its time is up both answer 409 ORDER_EXPIRED.
 */
export async function updateOrderStatus(req: Request, res: Response) {
  const branchId = req.branchId as string;
  const next = (req.body as { status?: unknown }).status;
  if (!oneOf(ORDER_STATUSES, next)) {
    res.status(400).json({ error: 'Invalid status' });
    return;
  }

  const existing = await Order.findOne({ id: req.params.id, branchId }).lean();
  if (!existing) {
    res.status(404).json({ error: 'Order not found' });
    return;
  }

  const timedOut = isExpired(existing) || (existing.status === 'cancelled' && existing.cancelReason === 'timeout');
  if (timedOut && (existing.status === 'pending' || next !== 'cancelled')) {
    res.status(409).json(EXPIRED);
    return;
  }
  const guard = checkTransition(existing.status, next);
  if (!guard.ok) {
    res.status(400).json({ error: guard.error });
    return;
  }
  if (guard.noop) {
    res.json(existing);
    return;
  }

  const now = new Date();
  const update: Record<string, unknown> = { status: next };
  if (next === 'ready') update.readyAt = now;
  if (next === 'completed') update.completedAt = now;
  if (existing.status === 'pending' && next === 'new') {
    update.acceptedAt = now;
    update.$unset = { acceptBy: 1 };
  }
  if (next === 'cancelled') update.cancelReason = existing.status === 'pending' ? 'declined' : 'staff';

  // Shelf goods (lib/stock.ts): accepting an app ticket holds them, handing it
  // over takes them off the shelf, cancelling lets go or puts them back.
  const needs = needsOf(existing.lines);
  const accepting = existing.status === 'pending' && next === 'new' && needs.length > 0;
  if (accepting) {
    const held = await reserve(branchId, needs);
    if (!held.ok) {
      outOfStock(res, held);
      return;
    }
    update.stock = 'reserved';
  }
  if (next === 'completed' && existing.stock === 'reserved') update.stock = 'consumed';
  if (next === 'cancelled' && existing.stock) update.$unset = { ...((update.$unset as object) ?? {}), stock: 1 };

  // Only applies if nobody else moved the ticket since it was read: another
  // screen of this branch, or the expiry sweep racing an Accept.
  const unchanged: Record<string, unknown> = { id: req.params.id, branchId, status: existing.status };
  if (existing.status === 'pending') unchanged.acceptBy = { $gt: now };
  const order = await Order.findOneAndUpdate(unchanged, update, { new: true, projection: { _id: 0 } }).lean();
  if (!order && accepting) await release(branchId, needs);
  if (order && needs.length) {
    // Only the request that moved the ticket gets here, so each runs once.
    if (next === 'completed' && existing.stock === 'reserved') await consume(branchId, needs, { fromHold: true, orderId: order.id, actor: actorOf(req), channel: existing.channel });
    if (next === 'cancelled' && existing.stock === 'reserved') await release(branchId, needs);
    if (next === 'cancelled' && existing.stock === 'consumed') await giveBack(branchId, needs, { orderId: order.id, actor: actorOf(req), channel: existing.channel });
  }
  if (!order) {
    const current = await Order.findOne({ id: req.params.id, branchId }, { _id: 0 }).lean();
    if (current && (isExpired(current) || current.cancelReason === 'timeout')) {
      res.status(409).json(EXPIRED);
    } else {
      res.status(409).json({ error: 'This ticket was just changed on another screen.', code: 'ORDER_CHANGED', order: current });
    }
    return;
  }

  // Points are earned once a ticket is actually handed over, not when it is
  // merely placed — cancelling before completion earns nothing.
  if (next === 'completed' && existing.customerId) {
    await earnForOrder(branchId, existing.customerId, order, actorOf(req));
  }

  // Not awaited: the barista's board should not wait on Firebase. A declined
  // ticket restores the cart before the customer is told, so "Try again" finds it.
  if (order.cancelReason === 'declined') void afterRejected(order);
  else void notifyOrderStatus(order);
  // Other screens on this branch (a second till, the owner's view) catch up.
  publishOrder(order);

  res.json(order);
}
