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

/** 1 point per whole currency unit spent, credited when a ticket completes. */
export function pointsForTotal(total: number): number {
  return Math.floor(total);
}
