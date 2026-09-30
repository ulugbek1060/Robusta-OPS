import { applicationDefault, cert, getApps, initializeApp } from 'firebase-admin/app';
import { getMessaging } from 'firebase-admin/messaging';
import { env } from '../config/env.js';
import { Branch } from '../models/Branch.js';
import { PushDevice } from '../models/PushDevice.js';
import type { OrderDoc } from '../models/Order.js';

export interface PushMessage {
  title: string;
  body: string;
  /** FCM data values must be strings. */
  data: Record<string, string>;
  /** Replaces an earlier notification with the same tag instead of stacking. */
  tag: string;
}

interface PushProvider {
  /** Returns the tokens the push service says are gone for good. */
  send(tokens: string[], message: PushMessage): Promise<{ deadTokens: string[] }>;
}

/** Development only: prints the notification instead of sending it. */
const consoleProvider: PushProvider = {
  async send(tokens, message) {
    console.log(`[push:dev] to ${tokens.length} device(s): ${message.title} — ${message.body}`, message.data);
    return { deadTokens: [] };
  },
};

const DEAD_TOKEN_CODES = new Set(['messaging/registration-token-not-registered', 'messaging/invalid-registration-token']);

function createFcmProvider(): PushProvider {
  const app =
    getApps()[0] ??
    initializeApp({
      credential: env.firebaseServiceAccount ? cert(JSON.parse(env.firebaseServiceAccount)) : applicationDefault(),
    });
  const messaging = getMessaging(app);

  return {
    async send(tokens, message) {
      const result = await messaging.sendEachForMulticast({
        tokens,
        notification: { title: message.title, body: message.body },
        data: message.data,
        android: {
          priority: 'high',
          notification: { channelId: 'order_status', sound: 'default', tag: message.tag },
        },
        apns: {
          headers: { 'apns-collapse-id': message.tag },
          payload: { aps: { sound: 'default' } },
        },
      });
      const deadTokens: string[] = [];
      result.responses.forEach((r, i) => {
        if (r.success) return;
        if (r.error && DEAD_TOKEN_CODES.has(r.error.code)) deadTokens.push(tokens[i]);
        else console.error('[push] FCM send failed', r.error?.code, r.error?.message);
      });
      return { deadTokens };
    },
  };
}

let provider: PushProvider | null | undefined;

/**
 * The push service, or `null` when none is usable — then notifications are
 * skipped and ordering carries on. The console provider is refused in
 * production so a misconfigured server does not silently pretend to notify.
 */
function getPushProvider(): PushProvider | null {
  if (provider !== undefined) return provider;
  if (env.pushProvider === 'fcm') {
    try {
      provider = createFcmProvider();
    } catch (err) {
      console.error('[push] could not start Firebase; push notifications are off', err);
      provider = null;
    }
  } else if (env.pushProvider === 'console') {
    provider = env.nodeEnv === 'production' ? null : consoleProvider;
  } else {
    provider = null;
  }
  return provider;
}

/** Sends to every device of one app account or guest, and forgets the tokens FCM rejects. */
async function pushToOwner(owner: { kind: 'customer' | 'guest'; id: string }, message: PushMessage) {
  const push = getPushProvider();
  if (!push) return;
  const devices = await PushDevice.find({ ownerKind: owner.kind, ownerId: owner.id }, { token: 1 }).lean();
  if (devices.length === 0) return;

  const { deadTokens } = await push.send([...new Set(devices.map((d) => d.token))], message);
  if (deadTokens.length > 0) await PushDevice.deleteMany({ token: { $in: deadTokens } });
}

function ownerOf(order: Pick<OrderDoc, 'appCustomerId' | 'guestId'>) {
  if (order.appCustomerId) return { kind: 'customer', id: order.appCustomerId } as const;
  if (order.guestId) return { kind: 'guest', id: order.guestId } as const;
  return null;
}

type StatusOrder = Pick<OrderDoc, 'id' | 'branchId' | 'status' | 'cancelReason' | 'appCustomerId' | 'guestId'>;

/**
 * What the customer is told when their ticket reaches `order.status`, or null
 * for a status that needs no notice (`pending`: they have just placed it).
 * `cafe` is the branch name, or "the café" if the branch is gone.
 */
function statusText(order: StatusOrder, cafe: string): { title: string; body: string } | null {
  const ticket = `order #${order.id}`;
  switch (order.status) {
    case 'new':
      return { title: 'Your order is confirmed', body: `Order #${order.id} was accepted by ${cafe} and is being prepared.` };
    case 'ready':
      return { title: 'Your order is ready', body: `Order #${order.id} is ready for pickup at ${cafe}.` };
    case 'completed':
      return { title: 'Enjoy your order', body: `Order #${order.id} has been picked up. Thanks for visiting ${cafe}!` };
    case 'cancelled':
      if (order.cancelReason === 'timeout') {
        return { title: 'Your order was not accepted', body: `The café didn't respond in time to ${ticket}. Please try your order again.` };
      }
      if (order.cancelReason === 'declined') {
        return { title: 'Your order was declined', body: `The café couldn't accept ${ticket}. Please try again.` };
      }
      return { title: 'Your order was cancelled', body: `Order #${order.id} was cancelled by ${cafe}. Sorry for the inconvenience.` };
    default:
      return null;
  }
}

/**
 * Tells the person who placed an app ticket where it has got to: confirmed,
 * ready, picked up or cancelled. Counter tickets have nobody to tell. Every
 * notice for one ticket shares a tag, so each replaces the one before it.
 * Never throws: a push failure must not fail the staff action that triggered it.
 */
export async function notifyOrderStatus(order: StatusOrder) {
  const owner = ownerOf(order);
  if (!owner) return;

  try {
    const branch = await Branch.findOne({ id: order.branchId }, { name: 1 }).lean();
    const text = statusText(order, branch?.name ?? 'the café');
    if (!text) return;
    await pushToOwner(owner, {
      ...text,
      data: { type: 'order_status', orderId: order.id, status: order.status, cancelReason: order.cancelReason ?? '', branchId: order.branchId },
      tag: `order-${order.id}`,
    });
  } catch (err) {
    console.error(`[push] could not notify order #${order.id}`, err);
  }
}
