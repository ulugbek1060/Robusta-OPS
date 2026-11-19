import { randomUUID } from 'node:crypto';
import { Customer } from '../models/Customer.js';
import { LoyaltySettings } from '../models/LoyaltySettings.js';
import { PointsMove, type PointsReason } from '../models/PointsMove.js';

/**
 * Loyalty points (docs/loyalty-points.md). Every change to a balance goes
 * through `movePoints`, which changes it with one conditional update (so two
 * tills cannot spend the same points) and then writes a PointsMove.
 *
 * Production MongoDB is a standalone `mongod`, so the two writes are not one
 * transaction. If the server dies between them the balance and its history
 * disagree by that one move; `pointsMismatches` finds such customers.
 */

export interface LoyaltyRules {
  enabled: boolean;
  /** How many sum buy one point. */
  earnPer: number;
}

/** The shop's rule before settings existed: 1 point per 1 000 sum, always on. */
export const DEFAULT_RULES: LoyaltyRules = { enabled: true, earnPer: 1000 };

export const EARN_PER_MIN = 100;
export const EARN_PER_MAX = 1_000_000;

export interface Actor {
  by: string;
  byName: string;
}

export const SYSTEM: Actor = { by: 'system', byName: 'System' };

export async function loadRules(): Promise<LoyaltyRules & { updatedAt?: Date; updatedBy?: string }> {
  const doc = await LoyaltySettings.findById('chain').lean();
  if (!doc) return { ...DEFAULT_RULES };
  return { enabled: doc.enabled, earnPer: doc.earnPer, updatedAt: doc.updatedAt, updatedBy: doc.updatedBy };
}

/** Points a ticket of `total` sum earns under `rules`; whole points, rounded down. */
export function pointsFor(total: number, rules: Pick<LoyaltyRules, 'earnPer'>): number {
  return Math.max(0, Math.floor(total / rules.earnPer));
}

interface MoveDetails {
  reason: PointsReason;
  actor: Actor;
  note?: string;
  orderId?: string;
  rule?: { earnPer: number };
}

/**
 * Adds `delta` (negative to take away) to one customer's balance and records
 * why. Never takes a balance below zero. Null when the customer is not at this
 * branch or has too few points; the caller tells those apart if it needs to.
 */
export async function movePoints(branchId: string, customerId: string, delta: number, details: MoveDetails) {
  const enough = delta < 0 ? { loyaltyPoints: { $gte: -delta } } : {};
  const customer = await Customer.findOneAndUpdate(
    { id: customerId, branchId, ...enough },
    { $inc: { loyaltyPoints: delta } },
    { new: true, projection: { _id: 0 } }
  ).lean();
  if (!customer) return null;

  const move = await PointsMove.create({
    id: randomUUID(),
    branchId,
    customerId,
    customerName: customer.name,
    delta,
    balanceAfter: customer.loyaltyPoints,
    reason: details.reason,
    orderId: details.orderId,
    rule: details.rule,
    by: details.actor.by,
    byName: details.actor.byName,
    note: details.note ?? '',
  });
  return { customer, move: move.toObject({ versionKey: false }) };
}

/** Credits a completed ticket under the current rules. Nothing when points are off or the ticket earns none. */
export async function earnForOrder(branchId: string, customerId: string, order: { id: string; total: number }, actor: Actor) {
  const rules = await loadRules();
  if (!rules.enabled) return null;
  const points = pointsFor(order.total, rules);
  if (points <= 0) return null;
  return movePoints(branchId, customerId, points, { reason: 'earn', actor, orderId: order.id, rule: { earnPer: rules.earnPer } });
}

/**
 * Gives every customer who has a balance but no history one `opening` move for
 * that balance, so history and balance agree from the start. Runs at startup;
 * a second run finds nobody left to open.
 */
export async function openExistingBalances(): Promise<number> {
  const unopened = await Customer.aggregate<{ id: string; branchId: string; name: string; loyaltyPoints: number }>([
    { $match: { loyaltyPoints: { $ne: 0 } } },
    {
      $lookup: {
        from: PointsMove.collection.name,
        let: { cid: '$id' },
        pipeline: [{ $match: { $expr: { $eq: ['$customerId', '$$cid'] } } }, { $limit: 1 }, { $project: { _id: 1 } }],
        as: 'moves',
      },
    },
    { $match: { moves: { $size: 0 } } },
    { $project: { _id: 0, id: 1, branchId: 1, name: 1, loyaltyPoints: 1 } },
  ]);
  if (!unopened.length) return 0;
  const at = new Date();
  await PointsMove.insertMany(
    unopened.map((c) => ({
      id: randomUUID(),
      branchId: c.branchId,
      customerId: c.id,
      customerName: c.name,
      delta: c.loyaltyPoints,
      balanceAfter: c.loyaltyPoints,
      reason: 'opening',
      by: SYSTEM.by,
      byName: SYSTEM.byName,
      note: '',
      at,
    }))
  );
  return unopened.length;
}

/** Customers whose history does not add up to their balance (an interrupted write). */
export async function pointsMismatches(branchId?: string) {
  const match = branchId ? { branchId } : {};
  const sums = await PointsMove.aggregate<{ _id: string; sum: number }>([{ $match: match }, { $group: { _id: '$customerId', sum: { $sum: '$delta' } } }]);
  const byId = new Map(sums.map((s) => [s._id, s.sum]));
  const customers = await Customer.find({ ...match, $or: [{ loyaltyPoints: { $ne: 0 } }, { id: { $in: [...byId.keys()] } }] }, { _id: 0, id: 1, branchId: 1, name: 1, loyaltyPoints: 1 }).lean();
  return customers
    .map((c) => ({ customerId: c.id, branchId: c.branchId, name: c.name, balance: c.loyaltyPoints, history: byId.get(c.id) ?? 0 }))
    .filter((c) => c.balance !== c.history);
}
