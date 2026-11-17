import { Cart, GUEST_CART_TTL_MS } from '../models/Cart.js';
import { Order, type OrderDoc } from '../models/Order.js';
import { publishOrder } from './orderEvents.js';
import { notifyOrderStatus } from './push.js';

/**
 * Mobile-app tickets start `pending` and wait for the branch to accept them.
 * If nobody accepts or declines one within `ORDER_ACCEPT_WINDOW_MS`, this
 * cancels it with reason `timeout`. The deadline lives on the ticket
 * (`acceptBy`), so it survives a restart and needs no board to be open.
 */

const SWEEP_MS = 10_000;

/** A pending ticket whose time is up, even if the sweep has not reached it yet. */
export function isExpired(o: Pick<OrderDoc, 'status' | 'acceptBy'>, now = Date.now()): boolean {
  return o.status === 'pending' && !!o.acceptBy && new Date(o.acceptBy).getTime() <= now;
}

/** The ticket as it should be reported: an overdue pending ticket reads as timed out. */
export function withExpiry<T extends Pick<OrderDoc, 'status' | 'acceptBy' | 'cancelReason'>>(o: T): T {
  return isExpired(o) ? { ...o, status: 'cancelled', cancelReason: 'timeout' } : o;
}

/**
 * After a pending ticket is declined or times out: put its items back in the
 * customer's cart so "Try again" is one tap, and tell them by push. A cart the
 * person has already started again wins. Never throws — the staff action or
 * sweep that got here has already happened.
 */
export async function afterRejected(order: Pick<OrderDoc, 'id' | 'branchId' | 'status' | 'lines' | 'appCustomerId' | 'guestId' | 'cancelReason'>) {
  const ownerId = order.appCustomerId || order.guestId;
  if (!ownerId) return;
  try {
    await Cart.updateOne(
      { customerId: ownerId },
      {
        $setOnInsert: {
          branchId: order.branchId,
          lines: order.lines.map((l) =>
            l.kind === 'product'
              ? { kind: 'product', productId: l.productId ?? l.menuItemId, variantId: l.variant?.id, qty: l.qty, ...(l.grind?.id ? { grind: l.grind.id } : {}) }
              : { menuItemId: l.menuItemId, qty: l.qty, ...(l.size?.id ? { sizeId: l.size.id } : {}) }
          ),
          updatedAt: new Date(),
          ...(order.appCustomerId ? {} : { expiresAt: new Date(Date.now() + GUEST_CART_TTL_MS) }),
        },
      },
      { upsert: true }
    );
  } catch (err) {
    console.error(`[orders] could not restore the cart of #${order.id}`, err);
  }
  await notifyOrderStatus(order);
}

let sweeping = false;

async function sweep() {
  if (sweeping) return;
  sweeping = true;
  try {
    const now = new Date();
    const due = await Order.find({ status: 'pending', acceptBy: { $lte: now } }, { id: 1 }).lean();
    if (due.length === 0) return;
    const ids = due.map((o) => o.id);
    // The status in the filter means a ticket accepted a moment ago is left alone.
    await Order.updateMany({ id: { $in: ids }, status: 'pending', acceptBy: { $lte: now } }, { status: 'cancelled', cancelReason: 'timeout' });
    const expired = await Order.find({ id: { $in: ids }, status: 'cancelled', cancelReason: 'timeout' }, { _id: 0 }).lean();
    for (const order of expired) {
      publishOrder(order);
      void afterRejected(order);
    }
    if (expired.length > 0) console.log(`[orders] ${expired.length} ticket(s) not accepted in time: ${expired.map((o) => `#${o.id}`).join(', ')}`);
  } catch (err) {
    console.error('[orders] expiry sweep failed', err);
  } finally {
    sweeping = false;
  }
}

export function startExpirySweep(): void {
  void sweep();
  setInterval(() => void sweep(), SWEEP_MS).unref();
}
