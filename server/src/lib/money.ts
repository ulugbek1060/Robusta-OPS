/** Rounds to cents, so sums of prices do not drift into 12.000000001. */
export function round2(n: number): number {
  return Math.round(n * 100) / 100;
}
