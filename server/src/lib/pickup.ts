import { PICKUP } from '../config/orders.js';

/**
 * When the customer collects an app order (docs/pickup-time.md):
 *
 * - `asap` — the barista starts now; it is ready after the prep estimate.
 * - `scheduled` — ready for a time the customer chose ("in 15 min", or a slot
 *   from the picker). The barista starts it so it is ready then.
 *
 * Either way the ticket stores `pickupAt`: the moment it should be ready.
 */
export type PickupMode = 'asap' | 'scheduled';
export const PICKUP_MODES = ['asap', 'scheduled'] as const;

const MINUTE_MS = 60 * 1000;

/**
 * Minutes to make the order: its slowest item's `prepMinutes` (items are made
 * side by side), or the default when none is recorded, kept within bounds.
 */
export function prepEstimateMinutes(items: { prepMinutes?: number | null }[]): number {
  const known = items.map((i) => i.prepMinutes).filter((m): m is number => typeof m === 'number' && m > 0);
  const slowest = known.length ? Math.max(...known) : PICKUP.defaultPrepMinutes;
  return Math.min(PICKUP.maxPrepMinutes, Math.max(PICKUP.minPrepMinutes, Math.ceil(slowest)));
}

/** "HH:mm" to minutes after midnight, or null. */
function clockMinutes(hhmm: string | null | undefined): number | null {
  const m = /^(\d{1,2}):(\d{2})$/.exec(hhmm?.trim() ?? '');
  if (!m) return null;
  const h = Number(m[1]);
  const min = Number(m[2]);
  return h < 24 && min < 60 ? h * 60 + min : null;
}

/** The branch's wall clock for [d]: its day (as a number) and minutes after midnight. */
function local(d: Date): { day: number; minutes: number } {
  const shifted = new Date(d.getTime() + PICKUP.branchUtcOffsetMinutes * MINUTE_MS);
  return {
    day: Math.floor(shifted.getTime() / (24 * 60 * MINUTE_MS)),
    minutes: shifted.getUTCHours() * 60 + shifted.getUTCMinutes(),
  };
}

export type PickupResult = { ok: true; mode: PickupMode; at: Date } | { ok: false; error: string };

/**
 * Reads `pickup` from the order body: absent or `{ mode: 'asap' }`, or
 * `{ mode: 'scheduled', at: ISO time }`. A scheduled time sooner than the
 * order can be made is moved to the earliest it can (the customer may have
 * sat on the cart screen); one in the past, too far ahead, on another day or
 * after the branch closes is refused.
 */
export function readPickup(raw: unknown, now: Date, prepMinutes: number, branch: { opensAt?: string | null; closesAt?: string | null }): PickupResult {
  const earliest = new Date(now.getTime() + prepMinutes * MINUTE_MS);
  const body = (raw ?? {}) as { mode?: unknown; at?: unknown };
  if (raw === undefined || raw === null || body.mode === undefined || body.mode === 'asap') {
    return { ok: true, mode: 'asap', at: earliest };
  }
  if (body.mode !== 'scheduled') return { ok: false, error: 'Pickup must be "asap" or "scheduled".' };

  const at = typeof body.at === 'string' ? new Date(body.at) : null;
  if (!at || Number.isNaN(at.getTime())) return { ok: false, error: 'Choose a pickup time.' };
  if (at.getTime() < now.getTime() - PICKUP.graceMinutes * MINUTE_MS) {
    return { ok: false, error: 'That pickup time has passed. Choose another.' };
  }
  if (at.getTime() > now.getTime() + PICKUP.maxAheadMinutes * MINUTE_MS) {
    return { ok: false, error: 'Choose a pickup time within the next few hours.' };
  }

  // Same day at the branch, and no later than closing. Hours that run past
  // midnight (closes before it opens) are not checked against the clock.
  const open = clockMinutes(branch.opensAt);
  const close = clockMinutes(branch.closesAt);
  const when = local(at);
  if (open !== null && close !== null && close > open) {
    if (when.day !== local(now).day || when.minutes > close) {
      return { ok: false, error: `The branch closes at ${branch.closesAt}. Choose an earlier time.` };
    }
  }

  return { ok: true, mode: 'scheduled', at: at < earliest ? earliest : at };
}
