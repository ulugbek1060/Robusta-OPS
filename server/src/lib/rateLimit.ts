/**
 * A sliding-window counter keyed by string (an IP address, here). It lives in
 * process memory, so the limit is per server instance and resets on restart —
 * fine as a first line against one client hammering the SMS endpoint; the
 * per-phone limits are the ones kept in the database.
 */
export function createWindowLimiter(max: number, windowMs: number) {
  const hits = new Map<string, number[]>();

  // Without this every distinct key would be remembered forever.
  setInterval(() => {
    const cutoff = Date.now() - windowMs;
    for (const [key, times] of hits) {
      if (times[times.length - 1] <= cutoff) hits.delete(key);
    }
  }, windowMs).unref();

  return {
    /** Records a hit; `retryAfterSec` is set when the key is over the limit. */
    take(key: string): { ok: true } | { ok: false; retryAfterSec: number } {
      const now = Date.now();
      const times = (hits.get(key) ?? []).filter((t) => now - t < windowMs);
      if (times.length >= max) {
        hits.set(key, times);
        return { ok: false, retryAfterSec: Math.max(1, Math.ceil((times[0] + windowMs - now) / 1000)) };
      }
      times.push(now);
      hits.set(key, times);
      return { ok: true };
    },
  };
}
