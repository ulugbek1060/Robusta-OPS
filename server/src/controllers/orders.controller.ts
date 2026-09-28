import type { Request, Response } from 'express';
import { MenuItem } from '../models/MenuItem.js';
import { Order, ORDER_STATUSES } from '../models/Order.js';
import { Customer } from '../models/Customer.js';
import { CHANNELS, ORDER_ID_BASE, pointsForTotal } from '../config/orders.js';
import { findOrCreateCustomer } from './customers.controller.js';
import { branchFilter } from '../middleware/session.js';
import { andFilters, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';
import { notifyOrderReady } from '../lib/push.js';
import { publishOrder } from '../lib/orderEvents.js';

interface CreateOrderLine {
  menuItemId: string;
  qty: number;
}

/**
 * Orders for this branch, newest first, one page at a time. `?all=true` is what
 * the Live orders board uses — it needs the whole open queue, not a page of it.
 */
export async function listOrders(req: Request, res: Response) {
  const query = readPageQuery(req);

  const status = typeof req.query.status === 'string' && ORDER_STATUSES.includes(req.query.status as (typeof ORDER_STATUSES)[number])
    ? { status: req.query.status }
    : null;
  const channel = typeof req.query.channel === 'string' && (CHANNELS as readonly string[]).includes(req.query.channel)
    ? { channel: req.query.channel }
    : null;

  let placed: Record<string, unknown> | null = null;
  const days = Number(req.query.days);
  if (Number.isFinite(days) && days > 0) {
    placed = { placedAt: { $gte: new Date(Date.now() - days * 24 * 60 * 60 * 1000) } };
  }

  // Explicit day range — `?from=2026-08-01&to=2026-08-31` — takes over from
  // `days` when either bound is given. `to` runs through the end of that day
  // so a single-day filter (from === to) still matches everything placed on it.
  let placedRange: Record<string, unknown> | null = null;
  const from = typeof req.query.from === 'string' && req.query.from ? new Date(req.query.from) : null;
  const to = typeof req.query.to === 'string' && req.query.to ? new Date(req.query.to) : null;
  if ((from && !Number.isNaN(from.getTime())) || (to && !Number.isNaN(to.getTime()))) {
    const range: Record<string, Date> = {};
    if (from && !Number.isNaN(from.getTime())) range.$gte = from;
    if (to && !Number.isNaN(to.getTime())) range.$lte = new Date(to.getTime() + 24 * 60 * 60 * 1000 - 1);
    placedRange = { placedAt: range };
  }

  const filter = andFilters(
    branchFilter(req),
    status,
    channel,
    placedRange || placed,
    searchFilter(req.query.q, ['id', 'customerName', 'customerPhone'])
  );
  res.json(await paginate(Order, filter, query, { sort: { placedAt: -1, _id: -1 } }));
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

  const channel = (CHANNELS as readonly string[]).includes(body.channel || '') ? (body.channel as (typeof CHANNELS)[number]) : 'counter';
  const customerName = body.customerName?.trim() || 'Walk-in';
  const customerPhone = body.customerPhone?.trim() || '';

  if (!Array.isArray(body.lines) || body.lines.length === 0) {
    res.status(400).json({ error: 'Add at least one item to the ticket.' });
    return;
  }

  // The menu is chain-wide, so every branch builds tickets from the same
  // catalogue at the same prices. The ticket itself still belongs to one branch.
  const ids = body.lines.map((l) => l.menuItemId);
  const items = await MenuItem.find({ id: { $in: ids } }).lean();
  const byId = new Map(items.map((i) => [i.id, i]));

  const lines = [];
  for (const line of body.lines) {
    const item = byId.get(line.menuItemId);
    const qty = Math.max(1, Math.floor(Number(line.qty) || 1));
    if (!item) continue;
    lines.push({ menuItemId: item.id, name: item.name, qty, price: item.price });
  }
  if (lines.length === 0) {
    res.status(400).json({ error: 'None of the selected items could be found.' });
    return;
  }

  const total = Math.round(lines.reduce((a, l) => a + l.price * l.qty, 0) * 100) / 100;

  const customer = customerPhone ? await findOrCreateCustomer(branchId, customerName, customerPhone) : null;

  // Ticket numbers run across the whole chain, so #1043 is one ticket
  // company-wide rather than one per filial.
  const orderCount = await Order.countDocuments();
  const id = String(ORDER_ID_BASE + orderCount + 1);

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
  });

  publishOrder(order.toObject());
  res.status(201).json(order);
}

const STATUS_RANK: Record<string, number> = { new: 0, ready: 1, completed: 2 };

/**
 * Tickets move forward, or to cancelled. Moving backwards is refused, and a
 * cancelled ticket cannot be reopened — the same rule amper uses for orders,
 * scaled down: no delivery step, no payment-method capture.
 */
function checkTransition(from: string, to: string): { ok: boolean; noop?: boolean; error?: string } {
  if (from === to) return { ok: true, noop: true };
  if (from === 'cancelled') return { ok: false, error: 'A cancelled ticket cannot be reopened.' };
  if (from === 'completed') return { ok: false, error: 'A completed ticket is closed.' };
  if (to === 'cancelled') return { ok: true };
  if (STATUS_RANK[to] < STATUS_RANK[from]) return { ok: false, error: `A ticket cannot go back from ${from} to ${to}.` };
  return { ok: true };
}

export async function updateOrderStatus(req: Request, res: Response) {
  const branchId = req.branchId as string;
  const { status } = req.body as { status?: string };
  if (!status || !ORDER_STATUSES.includes(status as (typeof ORDER_STATUSES)[number])) {
    res.status(400).json({ error: 'Invalid status' });
    return;
  }

  const existing = await Order.findOne({ id: req.params.id, branchId }).lean();
  if (!existing) {
    res.status(404).json({ error: 'Order not found' });
    return;
  }

  const next = status as (typeof ORDER_STATUSES)[number];
  const guard = checkTransition(existing.status, next);
  if (!guard.ok) {
    res.status(400).json({ error: guard.error });
    return;
  }
  if (guard.noop) {
    res.json(existing);
    return;
  }

  const update: Record<string, unknown> = { status: next };
  if (next === 'ready') update.readyAt = new Date();
  if (next === 'completed') update.completedAt = new Date();

  const order = await Order.findOneAndUpdate({ id: req.params.id, branchId }, update, { new: true, projection: { _id: 0 } }).lean();

  // Points are earned once a ticket is actually handed over, not when it is
  // merely placed — cancelling before completion earns nothing.
  if (next === 'completed' && existing.customerId) {
    await Customer.updateOne({ id: existing.customerId, branchId }, { $inc: { loyaltyPoints: pointsForTotal(existing.total) } });
  }

  // Not awaited: the barista's board should not wait on Firebase.
  if (next === 'ready' && order) void notifyOrderReady(order);
  // Other screens on this branch (a second till, the owner's view) catch up.
  publishOrder(order);

  res.json(order);
}
