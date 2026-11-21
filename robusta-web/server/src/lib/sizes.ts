/**
 * Drink sizes. Every menu item can be sold in up to three fixed sizes — S, M
 * and L — each with its own full price (not a difference) and an optional
 * volume. Each size is switched on or off from the admin panel; a switched-off
 * size keeps its price, so turning it back on needs no retyping.
 *
 * An item with no size switched on is a one-price item (pastries, food) and is
 * sold at its `price`. An item with sizes keeps `price` equal to its default
 * size's price, so lists and older clients still show a sensible number.
 */

export const SIZE_IDS = ['s', 'm', 'l'] as const;
export type SizeId = (typeof SIZE_IDS)[number];

export const SIZE_LABELS: Record<SizeId, string> = { s: 'S', m: 'M', l: 'L' };

/** M is the default whenever it is on; otherwise the smallest size that is. */
const DEFAULT_ORDER: SizeId[] = ['m', 's', 'l'];

export interface StoredSize {
  id: SizeId;
  enabled: boolean;
  price: number;
  volumeMl?: number | null;
}

interface HasSizes {
  sizes?: unknown;
}

export function isSizeId(v: unknown): v is SizeId {
  return typeof v === 'string' && (SIZE_IDS as readonly string[]).includes(v);
}

/** The item's stored sizes, in S/M/L order. Tolerates items saved before sizes existed. */
export function storedSizes(item: HasSizes): StoredSize[] {
  const raw = Array.isArray(item.sizes) ? (item.sizes as StoredSize[]) : [];
  return SIZE_IDS.map((id) => raw.find((s) => s?.id === id)).filter((s): s is StoredSize => !!s);
}

/** The sizes a customer can order right now, in S/M/L order. */
export function enabledSizes(item: HasSizes): StoredSize[] {
  return storedSizes(item).filter((s) => s.enabled);
}

export function defaultSize(item: HasSizes): StoredSize | null {
  const on = enabledSizes(item);
  for (const id of DEFAULT_ORDER) {
    const s = on.find((x) => x.id === id);
    if (s) return s;
  }
  return null;
}

/** The sizes as the mobile app reads them (docs/mobile-item-options.md): only those switched on. */
export function appSizes(item: HasSizes) {
  const def = defaultSize(item);
  return enabledSizes(item).map((s) => ({
    id: s.id,
    label: SIZE_LABELS[s.id],
    ...(s.volumeMl ? { volumeMl: s.volumeMl } : {}),
    price: s.price,
    default: s.id === def?.id,
  }));
}

/** What a ticket or cart line shows of its size. */
export function sizeView(s: Pick<StoredSize, 'id' | 'volumeMl'>) {
  return { id: s.id, label: SIZE_LABELS[s.id], ...(s.volumeMl ? { volumeMl: s.volumeMl } : {}) };
}

export type SizeChoice =
  | { ok: true; size: StoredSize | null }
  | { ok: false };

/**
 * The size a line is sold in. `requested` absent (or the item has no sizes):
 * the default. A size that is unknown or switched off is refused — callers
 * decide whether that is a client error or a stale choice to fall back from.
 */
export function chooseSize(item: HasSizes, requested: unknown): SizeChoice {
  const def = defaultSize(item);
  if (!def) return { ok: true, size: null };
  if (requested === undefined || requested === null || requested === '') return { ok: true, size: def };
  const size = enabledSizes(item).find((s) => s.id === requested);
  return size ? { ok: true, size } : { ok: false };
}

/** The unit price of [item] in [size]. */
export function priceIn(item: { price: number }, size: StoredSize | null): number {
  return size ? size.price : item.price;
}

/**
 * Reads the admin panel's size list: `[{ id: 's'|'m'|'l', enabled, price, volumeMl? }]`.
 * Sizes left out are stored switched off. A switched-on size needs a price
 * above zero; a switched-off one may have none yet.
 */
export function parseSizes(v: unknown): { ok: true; value: StoredSize[] } | { ok: false; error: string } {
  if (!Array.isArray(v)) return { ok: false, error: 'sizes must be a list of { id, enabled, price }.' };
  const byId = new Map<SizeId, StoredSize>();
  for (const raw of v) {
    const row = (raw ?? {}) as Record<string, unknown>;
    if (!isSizeId(row.id)) return { ok: false, error: 'Size must be one of S, M, L.' };
    if (byId.has(row.id)) return { ok: false, error: 'Each size can be listed only once.' };

    const enabled = row.enabled === true;
    const priceRaw = row.price === null || row.price === undefined || row.price === '' ? 0 : Number(row.price);
    if (!Number.isFinite(priceRaw) || priceRaw < 0) return { ok: false, error: 'Size prices must be zero or more.' };
    if (enabled && priceRaw <= 0) return { ok: false, error: 'Every size that is on needs a price greater than zero.' };

    let volumeMl: number | null = null;
    if (row.volumeMl !== null && row.volumeMl !== undefined && row.volumeMl !== '') {
      const n = Number(row.volumeMl);
      if (!Number.isFinite(n) || n <= 0 || n > 5000) return { ok: false, error: 'Volume must be between 1 and 5000 ml.' };
      volumeMl = Math.round(n);
    }

    byId.set(row.id, { id: row.id, enabled, price: priceRaw, ...(volumeMl ? { volumeMl } : {}) });
  }
  return { ok: true, value: SIZE_IDS.map((id) => byId.get(id)).filter((s): s is StoredSize => !!s) };
}
