import type { Request, Response } from 'express';
import { Customer } from '../models/Customer.js';
import { Order } from '../models/Order.js';
import { slugify, uniqueSlug } from '../lib/ids.js';
import { branchFilter } from '../middleware/session.js';
import { andFilters, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';
import { trimmedText } from '../lib/parse.js';
import { normalizePhone, samePhone } from '../lib/phone.js';
import { movePoints } from '../lib/points.js';
import { actorOf } from './stock.controller.js';

/**
 * Reuses the customer already on file at this branch for this phone number, or
 * opens a new one. Branches are independent, so the same number walking into
 * two filials is two customers with two separate loyalty balances.
 */
export async function findOrCreateCustomer(branchId: string, name: string, phone: string) {
  const trimmedPhone = phone.trim();
  if (!trimmedPhone) return null;

  // As written first, then the same number written another way.
  const digits = normalizePhone(trimmedPhone);
  const existing =
    (await Customer.findOne({ branchId, phone: trimmedPhone })) ?? (digits ? await Customer.findOne({ branchId, phone: samePhone(digits) }) : null);
  if (existing) return existing;

  const id = await uniqueSlug(`${branchId}-${slugify(name) || 'guest'}`, (candidate) => Customer.exists({ id: candidate }).then(Boolean));
  return Customer.create({ id, branchId, name: name.trim() || 'Guest', phone: trimmedPhone });
}

export interface CustomerStats {
  orderCount: number;
  /** Sum of completed tickets only. */
  spent: number;
  lastOrderAt: Date | null;
}

const NO_STATS: CustomerStats = { orderCount: 0, spent: 0, lastOrderAt: null };

/**
 * Order count, money spent and last visit for the given customers, in one
 * aggregate over just those ids — so the Customers table never needs the
 * branch's whole order history on the client.
 */
async function statsFor(branchId: string | undefined, customerIds: string[]): Promise<Map<string, CustomerStats>> {
  if (customerIds.length === 0) return new Map();
  const rows = await Order.aggregate<{ _id: string } & CustomerStats>([
    { $match: { ...(branchId ? { branchId } : {}), customerId: { $in: customerIds } } },
    {
      $group: {
        _id: '$customerId',
        orderCount: { $sum: 1 },
        spent: { $sum: { $cond: [{ $eq: ['$status', 'completed'] }, '$total', 0] } },
        lastOrderAt: { $max: '$placedAt' },
      },
    },
  ]);
  return new Map(rows.map(({ _id, ...stats }) => [_id, stats]));
}

/**
 * `?members=true` is the loyalty view: only customers holding points, most
 * points first, plus a `summary` of the whole branch (points outstanding and
 * how many hold any) — so the staff app pages it instead of loading everyone.
 */
export async function listCustomers(req: Request, res: Response) {
  const query = readPageQuery(req);
  const members = req.query.members === 'true';
  const filter = andFilters(
    branchFilter(req),
    members ? { loyaltyPoints: { $gt: 0 } } : null,
    searchFilter(req.query.q, ['name', 'phone', 'email'])
  );
  const sort = members ? { loyaltyPoints: -1, name: 1, _id: 1 } : { name: 1, _id: 1 };
  const page = await paginate<{ id: string; branchId: string }>(Customer, filter, query, { sort });
  const stats = await statsFor(req.branchId, page.docs.map((c) => c.id));
  const body: Record<string, unknown> = { ...page, docs: page.docs.map((c) => ({ ...c, ...(stats.get(c.id) ?? NO_STATS) })) };
  if (members) {
    const [totals] = await Customer.aggregate<{ outstanding: number; enrolled: number }>([
      { $match: { ...(req.branchId ? { branchId: req.branchId } : {}), loyaltyPoints: { $gt: 0 } } },
      { $group: { _id: null, outstanding: { $sum: '$loyaltyPoints' }, enrolled: { $sum: 1 } } },
    ]);
    body.summary = { outstanding: totals?.outstanding ?? 0, enrolled: totals?.enrolled ?? 0 };
  }
  res.json(body);
}

/** How many of a customer's tickets the detail panel shows; the totals still count them all. */
const RECENT_ORDERS = 50;

export async function getCustomer(req: Request, res: Response) {
  const branchId = req.branchId as string;
  const customer = await Customer.findOne({ id: req.params.id, branchId }).lean();
  if (!customer) {
    res.status(404).json({ error: 'Customer not found' });
    return;
  }
  const [orders, stats] = await Promise.all([
    Order.find({ customerId: customer.id, branchId }, { _id: 0 }).sort({ placedAt: -1, _id: -1 }).limit(RECENT_ORDERS).lean(),
    statsFor(branchId, [customer.id]),
  ]);
  res.json({ customer, orders, stats: stats.get(customer.id) ?? NO_STATS });
}

export async function updateCustomer(req: Request, res: Response) {
  const branchId = req.branchId as string;
  const body = req.body as Record<string, unknown>;
  const update: Record<string, unknown> = {};

  if (typeof body.name === 'string' && body.name.trim()) update.name = body.name.trim();
  if (typeof body.email === 'string') update.email = body.email.trim();
  if (typeof body.phone === 'string' && body.phone.trim()) {
    const phone = body.phone.trim();
    // Only a clash inside the same branch matters — the number may well be on
    // file at another filial, as a different customer.
    const digits = normalizePhone(phone);
    const number = digits ? samePhone(digits) : phone;
    // The number they already have, only spaced differently, is not a change.
    if (!(await Customer.exists({ branchId, phone: number, id: req.params.id }))) {
      if (await Customer.exists({ branchId, phone: number, id: { $ne: req.params.id } })) {
        res.status(400).json({ error: 'Another customer at this branch already uses that phone number.' });
        return;
      }
      update.phone = phone;
    }
  }

  const customer = await Customer.findOneAndUpdate({ id: req.params.id, branchId }, update, { new: true }).lean();
  if (!customer) {
    res.status(404).json({ error: 'Customer not found' });
    return;
  }
  res.json(customer);
}

/**
 * Manual loyalty correction — a goodwill credit, a fix — with the reason it
 * was made, which lands in the points history (docs/loyalty-points.md).
 */
export async function adjustPoints(req: Request, res: Response) {
  const branchId = req.branchId as string;
  const body = req.body as { delta?: unknown; note?: unknown };
  const delta = Math.round(Number(body.delta));
  if (!Number.isFinite(delta) || delta === 0) {
    res.status(400).json({ error: 'Enter a non-zero number of points.' });
    return;
  }
  const note = trimmedText(body.note);
  if (!note) {
    res.status(400).json({ error: 'Write why the points are changing.', code: 'NOTE_REQUIRED' });
    return;
  }

  const done = await movePoints(branchId, req.params.id, delta, { reason: 'manual', actor: actorOf(req), note: note.slice(0, 500) });
  if (done) {
    res.json(done.customer);
    return;
  }
  if (await Customer.exists({ id: req.params.id, branchId })) {
    res.status(400).json({ error: 'That would take the balance below zero.', code: 'POINTS_NOT_ENOUGH' });
  } else {
    res.status(404).json({ error: 'Customer not found' });
  }
}
