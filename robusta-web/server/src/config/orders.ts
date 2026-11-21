// Ticket numbers start here so a freshly seeded shop looks like it has been
// open for a while, matching the design's #1041-style ticket numbers.
export const ORDER_ID_BASE = 1040;

/** How long staff have to accept a mobile-app ticket before it is cancelled. */
export const ORDER_ACCEPT_WINDOW_MS = 2 * 60 * 1000;

/**
 * Why a ticket was cancelled: staff declined it while it was pending, nobody
 * answered it in time, or staff cancelled it after accepting.
 */
export const CANCEL_REASONS = ['declined', 'timeout', 'staff'] as const;
export type CancelReason = (typeof CANCEL_REASONS)[number];

export const CHANNELS = ['app', 'kiosk', 'counter'] as const;
export type Channel = (typeof CHANNELS)[number];

/**
 * Pickup times for app orders (lib/pickup.ts, docs/pickup-time.md). Branch
 * hours are wall-clock "HH:mm" at the branch; the offset turns a moment into
 * that clock (Uzbekistan: UTC+5 all year, no daylight saving).
 */
export const PICKUP = {
  defaultPrepMinutes: 5,
  minPrepMinutes: 3,
  maxPrepMinutes: 30,
  // How far ahead a pickup can be scheduled.
  maxAheadMinutes: 12 * 60,
  // A chosen time this far in the past still counts (clock drift, slow tap).
  graceMinutes: 2,
  branchUtcOffsetMinutes: Number(process.env.BRANCH_UTC_OFFSET_MINUTES ?? 300),
} as const;

/**
 * The default earning rule (1 point per 1 000 sum), for the seed scripts. Live
 * tickets earn under the owner's settings: lib/points.ts.
 */
export function pointsForTotal(total: number): number {
  return Math.floor(total / 1000);
}
