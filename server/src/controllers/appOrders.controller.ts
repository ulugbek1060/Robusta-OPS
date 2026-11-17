import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';
import { Cart } from '../models/Cart.js';
import { Customer } from '../models/Customer.js';
import { Order, ORDER_STATUSES, type OrderDoc } from '../models/Order.js';
import type { AppCustomerDoc } from '../models/AppCustomer.js';
import type { Shopper } from '../middleware/customerSession.js';
import { ORDER_ACCEPT_WINDOW_MS } from '../config/orders.js';
import { andFilters, paginate, readPageQuery } from '../lib/pagination.js';
import { slugify, uniqueSlug } from '../lib/ids.js';
import { isValidPhone, normalizePhone } from '../lib/phone.js';
import { createWindowLimiter } from '../lib/rateLimit.js';
import { cartView, storedFrom } from './appCart.controller.js';
import { publishOrder } from '../lib/orderEvents.js';
import { nextTicketId } from '../lib/ticketIds.js';
import { withExpiry } from '../lib/orderAcceptance.js';
import { roundSum } from '../lib/money.js';
import { oneOf } from '../lib/parse.js';
import { HOUR_MS } from '../lib/time.js';
import { APP_VISIBLE_BRANCH } from '../lib/branchVisibility.js';
import { readPickup } from '../lib/pickup.js';

const MAX_NOTE = 300;

// A guest's name and phone are unverified, so a ticket from one costs the branch
// real work on the strength of nothing. These cap that: per guest token, and per
// address for someone minting fresh guest tokens to get around the first.
const guestOrderLimiter = createWindowLimiter(5, HOUR_MS);
const guestIpOrderLimiter = createWindowLimiter(20, HOUR_MS);

/** Which tickets belong to the person asking — an account's, or a guest's. */
function ownTickets(req: Request): { appCustomerId: string } | { guestId: string } {
  const shopper = req.shopper as Shopper;
  return shopper.kind === 'customer' ? { appCustomerId: shopper.id } : { guestId: shopper.id };
}

/** A ticket as the customer sees it — no other customer's data, no internals. */
function orderView(order: OrderDoc, branchName: string | null) {
  const o = withExpiry(order);
  return {
    id: o.id,
    branchId: o.branchId,
    branchName,
    status: o.status,
    lines: o.lines.map((l) => ({
      kind: l.kind === 'product' ? 'product' : 'menu',
      menuItemId: l.menuItemId,
      ...(l.kind === 'product'
        ? {
            productId: l.productId ?? l.menuItemId,
            variant: l.variant ? { id: l.variant.id, label: l.variant.label, ...(l.variant.weightG ? { weightG: l.variant.weightG } : {}) } : null,
            grind: l.grind ? { id: l.grind.id, label: l.grind.label } : null,
          }
        : {}),
      name: l.name,
      qty: l.qty,
      sizeId: l.size?.id ?? null,
      size: l.size ? { id: l.size.id, label: l.size.label, ...(l.size.volumeMl ? { volumeMl: l.size.volumeMl } : {}) } : null,
      price: l.price,
      lineTotal: roundSum(l.price * l.qty),
    })),
    total: o.total,
    note: o.note,
    placedAt: o.placedAt,
    // While pending: when the branch's time to accept runs out.
    acceptBy: o.status === 'pending' ? (o.acceptBy ?? null) : null,
    acceptedAt: o.acceptedAt ?? null,
    // 'declined' or 'timeout' when the branch did not take the order; the app
    // offers to place it again.
    cancelReason: o.cancelReason ?? null,
    readyAt: o.readyAt ?? null,
    completedAt: o.completedAt ?? null,
    // When it should be ready: 'asap' (made straight away) or 'scheduled'.
    pickupMode: o.pickupMode ?? null,
    pickupAt: o.pickupAt ?? null,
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
 * An app ticket starts `pending`: it is offered to the branch, which has
 * `ORDER_ACCEPT_WINDOW_MS` to accept it before it is cancelled.
 */
async function insertTicket(fields: Omit<OrderDoc, 'id' | 'placedAt' | 'status'>) {
  const placedAt = new Date();
  return Order.create({
    ...fields,
    id: await nextTicketId(),
    status: 'pending',
    placedAt,
    acceptBy: new Date(placedAt.getTime() + ORDER_ACCEPT_WINDOW_MS),
  });
}

/**
 * Turns the cart into a ticket offered to the branch. It arrives with channel
 * 'app' and status 'pending'; once staff accept it, it is handled like any
 * other ticket. The app polls it to learn whether it was accepted.
 *
 * A signed-in customer's ticket carries their profile name and verified phone
 * and earns loyalty at that branch. A guest says who they are in the request
 * (`name`, and optionally `phone`); nothing about that is verified, so a guest
 * ticket is deliberately not tied to any branch loyalty record.
 */
export async function placeOrder(req: Request, res: Response) {
  const shopper = req.shopper as Shopper;
  const customer = req.appCustomer as AppCustomerDoc | undefined;
  const body = (req.body ?? {}) as { note?: unknown; name?: unknown; phone?: unknown; pickup?: unknown };

  if (body.note !== undefined && typeof body.note !== 'string') {
    res.status(400).json({ error: 'note must be text.' });
    return;
  }
  const note = (body.note ?? '').trim();
  if (note.length > MAX_NOTE) {
    res.status(400).json({ error: `Note must be at most ${MAX_NOTE} characters.` });
    return;
  }

  // Who the ticket is for.
  let ticketName = customer?.fullName ?? '';
  let ticketDigits = customer?.phone ?? '';
  if (shopper.kind === 'guest') {
    ticketName = typeof body.name === 'string' ? body.name.trim().replace(/\s+/g, ' ') : '';
    if (ticketName.length < 2 || ticketName.length > 80) {
      res.status(400).json({ error: 'Tell us your name (2–80 characters) so the barista can call it.', code: 'NAME_REQUIRED' });
      return;
    }
    if (body.phone !== undefined && body.phone !== null && body.phone !== '') {
      ticketDigits = normalizePhone(body.phone);
      if (!isValidPhone(ticketDigits)) {
        res.status(400).json({ error: 'Enter a valid phone number, or leave it out.' });
        return;
      }
    }
  }

  const cart = await Cart.findOne({ customerId: shopper.id }).lean();
  if (!cart || cart.lines.length === 0) {
    res.status(400).json({ error: 'Your cart is empty.', code: 'CART_EMPTY' });
    return;
  }

  if (!cart.branchId) {
    res.status(400).json({ error: 'Choose the branch that should prepare your order.', code: 'BRANCH_REQUIRED' });
    return;
  }
  const branch = await Branch.findOne({ id: cart.branchId, ...APP_VISIBLE_BRANCH }).lean();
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
  // Same for a size that was switched off: the cart now holds the default size
  // instead, which the customer confirms by ordering again.
  if (view.adjusted.length > 0) {
    await Cart.updateOne(
      { customerId: shopper.id, updatedAt: cart.updatedAt },
      { $set: { lines: view.lines.map(storedFrom), updatedAt: new Date() } }
    );
    const onlySizes = view.adjusted.every((a) => a.reason === 'size_removed');
    res.status(409).json({
      error: onlySizes ? 'A size you chose is no longer available.' : 'The branch has fewer of some products than you chose.',
      code: 'CART_CHANGED',
      cart: { ...view, adjusted: [] },
      adjusted: view.adjusted,
    });
    return;
  }

  // When it is collected. Checked against the cart's own prep estimate, so
  // "now" is never sooner than the drinks can be made.
  const pickup = readPickup(body.pickup, new Date(), view.prepMinutes, branch);
  if (!pickup.ok) {
    res.status(400).json({ error: pickup.error, code: 'PICKUP_INVALID' });
    return;
  }

  // Checked here, after everything that could be the customer's own mistake, so
  // a refused order (closed branch, sold-out item) does not use up an allowance.
  if (shopper.kind === 'guest') {
    const perGuest = guestOrderLimiter.take(shopper.id);
    const perIp = guestIpOrderLimiter.take(req.ip ?? 'unknown');
    const blocked = !perGuest.ok ? perGuest : !perIp.ok ? perIp : null;
    if (blocked) {
      res.set('Retry-After', String(blocked.retryAfterSec));
      res.status(429).json({ error: 'Too many orders. Sign in, or try again later.', retryAfterSec: blocked.retryAfterSec });
      return;
    }
  }

  // Claim the cart before building the ticket. Only one of two simultaneous
  // taps (or a tap racing a cart edit) can delete the exact version that was
  // just priced, so the same cart cannot become two tickets.
  const claimed = await Cart.findOneAndDelete({ customerId: shopper.id, updatedAt: cart.updatedAt }).lean();
  if (!claimed) {
    res.status(409).json({ error: 'Your cart just changed. Review it and try again.', code: 'CART_CHANGED' });
    return;
  }

  try {
    const branchCustomer = customer ? await branchCustomerFor(branch.id, customer.fullName, customer.phone) : null;
    const order = await insertTicket({
      branchId: branch.id,
      channel: 'app',
      customerId: branchCustomer?.id,
      ...(customer ? { appCustomerId: customer.id } : { guestId: shopper.id }),
      customerName: branchCustomer?.name || ticketName,
      customerPhone: ticketDigits ? `+${ticketDigits}` : '',
      note,
      lines: view.lines.map((l) =>
        l.kind === 'product'
          ? { kind: 'product', menuItemId: l.menuItemId, productId: l.productId, name: l.name, qty: l.qty, price: l.price, variant: l.variant, ...(l.grind ? { grind: l.grind } : {}) }
          : { menuItemId: l.menuItemId, name: l.name, qty: l.qty, price: l.price, ...(l.size ? { size: l.size } : {}) }
      ),
      total: view.total,
      pickupMode: pickup.mode,
      pickupAt: pickup.at,
    } as Omit<OrderDoc, 'id' | 'placedAt' | 'status'>);
    // Rings the branch's Live orders board straight away, for staff to accept.
    const { _id, ...ticket } = order.toObject();
    publishOrder(ticket);
    res.status(201).json(orderView(ticket as OrderDoc, branch.name));
  } catch (err) {
    // The ticket was not created, so give the cart back — unless the person has
    // already started a new one, which then wins.
    await Cart.updateOne(
      { customerId: shopper.id },
      {
        $setOnInsert: {
          branchId: claimed.branchId,
          lines: claimed.lines,
          updatedAt: claimed.updatedAt,
          ...(claimed.expiresAt ? { expiresAt: claimed.expiresAt } : {}),
        },
      },
      { upsert: true }
    );
    throw err;
  }
}

/** The shopper's own tickets across every branch, newest first. */
export async function listMyOrders(req: Request, res: Response) {
  const { status } = req.query;
  const filter = andFilters(ownTickets(req), oneOf(ORDER_STATUSES, status) ? { status } : null);

  const page = await paginate<OrderDoc>(Order, filter, readPageQuery(req), { sort: { placedAt: -1, _id: -1 } });
  const names = await branchNames([...new Set(page.docs.map((o) => o.branchId))]);
  res.json({ ...page, docs: page.docs.map((o) => orderView(o, names.get(o.branchId) ?? null)) });
}

export async function getMyOrder(req: Request, res: Response) {
  const order = await Order.findOne({ id: req.params.id, ...ownTickets(req) }, { _id: 0 }).lean();
  if (!order) {
    res.status(404).json({ error: 'Order not found' });
    return;
  }
  const names = await branchNames([order.branchId]);
  res.json(orderView(order as OrderDoc, names.get(order.branchId) ?? null));
}
