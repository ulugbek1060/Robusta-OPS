export const MENU_CATEGORIES = ['Coffee', 'Tea', 'Pastry', 'Food', 'Other'] as const;
export type MenuCategory = (typeof MENU_CATEGORIES)[number];

export const ROAST_LEVELS = ['Light', 'Medium', 'Dark'] as const;
export type RoastLevel = (typeof ROAST_LEVELS)[number];

/** One line of the recipe. `amount` is free text — "30 ml", "2 shots". */
export interface Ingredient {
  name: string;
  amount: string;
}

/** The fixed drink sizes. Each is switched on or off per item in the admin panel. */
export const SIZE_IDS = ['s', 'm', 'l'] as const;
export type SizeId = (typeof SIZE_IDS)[number];

export const SIZE_LABELS: Record<SizeId, string> = { s: 'S', m: 'M', l: 'L' };

/** One size of an item. `price` is the full price of that size; a size that is off keeps its price. */
export interface MenuSize {
  id: SizeId;
  enabled: boolean;
  price: number;
  volumeMl?: number | null;
}

/** The sizes that are switched on, in S/M/L order. Empty for a one-price item. */
export function enabledSizes(item: Pick<MenuItem, 'sizes'>): MenuSize[] {
  const sizes = item.sizes ?? [];
  return SIZE_IDS.map((id) => sizes.find((s) => s.id === id)).filter((s): s is MenuSize => !!s && s.enabled);
}

/** The size an order gets when none is chosen: M when it is on, otherwise the smallest that is (as the server decides). */
export function defaultSize(item: Pick<MenuItem, 'sizes'>): MenuSize | null {
  const on = enabledSizes(item);
  return on.find((s) => s.id === 'm') ?? on[0] ?? null;
}

/**
 * One chain-wide catalogue. Each branch sells it as is unless the owner
 * changed something there (not sold, own price): see `atBranch`.
 */
export interface MenuItem {
  id: string;
  name: string;
  category: MenuCategory;
  /** With sizes on, always the default size's price. */
  price: number;
  /** S, M and L as set up for this item — on or off. Absent or empty: one price. */
  sizes?: MenuSize[];
  description: string;
  /** Coffee detail — all optional; `null` in a patch clears the counts. */
  roast?: RoastLevel | '';
  origin?: string;
  caffeineMg?: number | null;
  calories?: number | null;
  prepMinutes?: number | null;
  ingredients?: Ingredient[];
  /** A path under /uploads on the API, set by the upload route. */
  imageUrl?: string;
  /** In the branch panel, a chain item's is as sold here (chain and branch both on). */
  available: boolean;
  archived?: boolean;
  /** The branch that owns the item, sold only there; null/absent = a chain item. */
  branchId?: string | null;
  /** Branch panel: the chain's own on/off, apart from this branch's. */
  chainAvailable?: boolean;
  /** False in the branch panel for a chain item: only the owner edits it. */
  editable?: boolean;
  /**
   * In the branch panel only: how this branch sells the item — sold here or
   * not, and its price and sizes here (the owner sets these per branch). The
   * fields above stay the chain's, which is what the editor edits.
   */
  atBranch?: AtBranch;
}

export interface AtBranch {
  listed: boolean;
  /** This branch's own on/off for the item (staff). */
  available?: boolean;
  price: number;
  sizes: MenuSize[];
  /** True when this branch has its own settings for the item. */
  overridden: boolean;
}

/** The item as this branch sells it (its price and sizes), or as the chain does outside a branch. */
export function soldHere(item: MenuItem): MenuItem {
  return item.atBranch ? { ...item, price: item.atBranch.price, sizes: item.atBranch.sizes } : item;
}

/** True when the item may be edited here (a branch's own item, or anything for the owner). */
export function canEdit(item: Pick<MenuItem, 'editable'>): boolean {
  return item.editable !== false;
}

/** False only when this branch does not sell the item. */
export function listedHere(item: Pick<MenuItem, 'atBranch'>): boolean {
  return item.atBranch?.listed ?? true;
}
