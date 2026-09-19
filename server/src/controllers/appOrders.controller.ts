import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';
import { Cart } from '../models/Cart.js';
import { Customer } from '../models/Customer.js';
import { Order, ORDER_STATUSES, type OrderDoc } from '../models/Order.js';
import type { AppCustomerDoc } from '../models/AppCustomer.js';
import { ORDER_ID_BASE } from '../config/orders.js';
import { andFilters, paginate, readPageQuery } from '../lib/pagination.js';
import { slugify, uniqueSlug } from '../lib/ids.js';
import { cartView, round2 } from './appCart.controller.js';

const MAX_NOTE = 300;

/** A ticket as the customer sees it — no other customer's data, no internals. */
function orderView(o: OrderDoc, branchName: string | null) {
  return {
    id: o.id,
    branchId: o.branchId,
    branchName,
    status: o.status,
    lines: o.lines.map((l) => ({ menuItemId: l.menuItemId, name: l.name, qty: l.qty, price: l.price, lineTotal: round2(l.price * l.qty) })),
    total: o.total,
    note: o.note,
    placedAt: o.placedAt,
    readyAt: o.readyAt ?? null,
    completedAt: o.completedAt ?? null,
  };
}

async function branchNames(ids: string[]): Promise<Map<string, string>> {
  const branches = await Branch.find({ id: { $in: ids } }, { id: 1, name: 1 }).lean();
  return new Map(branches.map((b) => [b.id, b.name]));
}

/**
 * The branch's loyalty record for this person, created on their first order
 * there. Staff type phone numbers in whatever shape they like
 * (`+998 90 111 22 01`), so a plain equality match against the app's
 * digits-only number would miss them and quietly split one person into two
 * customers. Matching ignores everything but the digits.
 */
async function branchCustomerFor(branchId: string, name: string, digits: string) {
  const asTyped = new RegExp(`^[^0-9]*${digits.split('').join('[^0-9]*')}[^0-9]*$`);
  const existing = await Customer.findOne({ branchId, phone: asTyped });
  if (existing) return existing;

  const id = await uniqueSlug(`${branchId}-${slugify(name)}`, (candidate) => Customer.exists({ id: candidate }).then(Boolean));
  return Customer.create({ id, branchId, name, phone: `+${digits}` });
}

/**
 * Ticket numbers run across the whole chain and come from a count, so two
 * orders placed at the same instant can pick the same number. The unique index
 * on `id` catches that; the loser recounts and tries again instead of failing.
 */
async function insertTicket(fields: Omit<OrderDoc, 'id' | 'placedAt' | 'status'>) {
  for (let attempt = 0; attempt < 5; attempt += 1) {
    const id = String(ORDER_ID_BASE + (await Order.countDocuments()) + 1);
    try {
      return await Order.create({ ...fields, id, status: 'new' });
    } catch (err) {
      if ((err as { code?: number }).code === 11000) continue;
      throw err;
    }
  }
  throw new Error('Could not allocate a ticket number. Try again.');
}

/**
 * Turns the cart into a ticket in the branch's own queue. It arrives with
 * channel 'app' and is handled by staff like any other ticket.
 */
export async function placeOrder(req: Request, res: Response) {
  const customer = req.appCustomer as AppCustomerDoc;
  const rawNote = (req.body as { note?: unknown } | undefined)?.note;
  if (rawNote !== undefined && typeof rawNote !== 'string') {
    res.status(400).json({ error: 'note must be text.' });
    return;
  }
  const note = (rawNote ?? '').trim();
  if (note.length > MAX_NOTE) {
    res.status(400).json({ error: `Note must be at most ${MAX_NOTE} characters.` });
    return;
  }

  const cart = await Cart.findOne({ customerId: customer.id }).lean();
  if (!cart || cart.lines.length === 0) {
    res.status(400).json({ error: 'Your cart is empty.', code: 'CART_EMPTY' });
    return;
  }

  const branch = await Branch.findOne({ id: cart.branchId, archived: { $ne: true } }).lean();
  if (!branch) {
    res.status(409).json({ error: 'That branch is no longer available. Choose another.', code: 'BRANCH_UNAVAILABLE' });
    return;
  }
  if (!branch.isOpen) {
    res.status(409).json({ error: `${branch.name} is closed right now.`, code: 'BRANCH_CLOSED' });
    return;
  }

  // If anything in the cart can no longer be sold, the customer is told and
  // decides — the order is never quietly placed without it.
  const view = await cartView(cart);
  if (view.removed.length > 0) {
    res.status(409).json({ error: 'Some items in your cart are no longer available.', code: 'CART_CHANGED', cart: view });
    return;
  }

  // Claim the cart before building the ticket. Only one of two simultaneous
  // taps (or a tap racing a cart edit) can delete the exact version that was
  // just priced, so the same cart cannot become two tickets.
  const claimed = await Cart.findOneAndDelete({ customerId: customer.id, updatedAt: cart.updatedAt }).lean();
  if (!claimed) {
    res.status(409).json({ error: 'Your cart just changed. Review it and try again.', code: 'CART_CHANGED' });
    return;
  }

  try {
    const branchCustomer = await branchCustomerFor(branch.id, customer.fullName, customer.phone);
    const order = await insertTicket({
      branchId: branch.id,
      channel: 'app',
      customerId: branchCustomer?.id,
      appCustomerId: customer.id,
      customerName: branchCustomer?.name || customer.fullName,
      customerPhone: `+${customer.phone}`,
      note,
      lines: view.lines.map((l) => ({ menuItemId: l.menuItemId, name: l.name, qty: l.qty, price: l.price })),
      total: view.total,
    } as Omit<OrderDoc, 'id' | 'placedAt' | 'status'>);
    res.status(201).json(orderView(order.toObject() as OrderDoc, branch.name));
  } catch (err) {
    // The ticket was not created, so give the cart back — unless the person has
    // already started a new one, which then wins.
    await Cart.updateOne(
      { customerId: customer.id },
      { $setOnInsert: { branchId: claimed.branchId, lines: claimed.lines, updatedAt: claimed.updatedAt } },
      { upsert: true }
    );
    throw err;
  }
}

/** The customer's own tickets across every branch, newest first. */
export async function listMyOrders(req: Request, res: Response) {
  const status =
    typeof req.query.status === 'string' && (ORDER_STATUSES as readonly string[]).includes(req.query.status)
      ? { status: req.query.status }
      : null;
  const filter = andFilters({ appCustomerId: (req.appCustomer as AppCustomerDoc).id }, status);

  const page = await paginate<OrderDoc>(Order, filter, readPageQuery(req), { sort: { placedAt: -1, _id: -1 } });
  const names = await branchNames([...new Set(page.docs.map((o) => o.branchId))]);
  res.json({ ...page, docs: page.docs.map((o) => orderView(o, names.get(o.branchId) ?? null)) });
}

export async function getMyOrder(req: Request, res: Response) {
  const order = await Order.findOne({ id: req.params.id, appCustomerId: (req.appCustomer as AppCustomerDoc).id }, { _id: 0 }).lean();
  if (!order) {
    res.status(404).json({ error: 'Order not found' });
    return;
  }
  const names = await branchNames([order.branchId]);
  res.json(orderView(order as OrderDoc, names.get(order.branchId) ?? null));
}
