import type { Request, Response } from 'express';
import { Customer } from '../models/Customer.js';
import { Order } from '../models/Order.js';
import { slugify, uniqueSlug } from '../lib/ids.js';
import { branchFilter } from '../middleware/session.js';
import { andFilters, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';
import { trimmedText } from '../lib/parse.js';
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

  const existing = await Customer.findOne({ branchId, phone: trimmedPhone });
  if (existing) return existing;

  const id = await uniqueSlug(`${branchId}-${slugify(name) || 'guest'}`, (candidate) => Customer.exists({ id: candidate }).then(Boolean));
  return Customer.create({ id, branchId, name: name.trim() || 'Guest', phone: trimmedPhone });
}

export async function listCustomers(req: Request, res: Response) {
  const query = readPageQuery(req);
  const filter = andFilters(branchFilter(req), searchFilter(req.query.q, ['name', 'phone', 'email']));
  res.json(await paginate(Customer, filter, query, { sort: { name: 1, _id: 1 } }));
}

export async function getCustomer(req: Request, res: Response) {
  const branchId = req.branchId as string;
  const customer = await Customer.findOne({ id: req.params.id, branchId }).lean();
  if (!customer) {
    res.status(404).json({ error: 'Customer not found' });
    return;
  }
  const orders = await Order.find({ customerId: customer.id, branchId }, { _id: 0 }).sort({ placedAt: -1 }).lean();
  res.json({ customer, orders });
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
    const clash = await Customer.exists({ branchId, phone, id: { $ne: req.params.id } });
    if (clash) {
      res.status(400).json({ error: 'Another customer at this branch already uses that phone number.' });
      return;
    }
    update.phone = phone;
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
