// Ticket numbers start here so a freshly seeded shop looks like it has been
// open for a while, matching the design's #1041-style ticket numbers.
export const ORDER_ID_BASE = 1040;

export const CHANNELS = ['app', 'kiosk', 'counter'] as const;
export type Channel = (typeof CHANNELS)[number];

/** 1 point per whole currency unit spent, credited when a ticket completes. */
export function pointsForTotal(total: number): number {
  return Math.floor(total);
}
