import type { MenuCategory, SizeId } from './menuItem';

/** One size of a row on a branch's "Menu & prices" page. `price` null: the chain price. */
export interface BranchMenuSize {
  id: SizeId;
  label: string;
  chainEnabled: boolean;
  chainPrice: number;
  /** False: this branch does not sell the size, though the chain does. */
  enabled: boolean;
  price: number | null;
}

/** A chain menu item as one branch sells it — `GET /owner/branches/:id/menu`. */
export interface BranchMenuRow {
  id: string;
  name: string;
  category: MenuCategory;
  imageUrl: string;
  /** Sold chain-wide at all. */
  available: boolean;
  /** False: this branch does not sell it. */
  listed: boolean;
  /** False: the branch's staff switched it off there (sold out, …). */
  branchAvailable?: boolean;
  chainPrice: number;
  /** A one-price item's price here; null = the chain price. */
  price: number | null;
  sizes: BranchMenuSize[];
  /** What a customer at this branch sees. */
  effective: { listed: boolean; price: number; sizes: { id: SizeId; label: string; price: number; default: boolean }[] };
  overridden: boolean;
}

/** One branch's row in an item's Branches block — `GET /owner/menu/:id/branches`. */
export interface ItemAtBranch extends BranchMenuRow {
  branchId: string;
  branchName: string;
}

export interface BranchMenuPatch {
  listed?: boolean;
  /** The branch staff's own switch; the owner can turn it back on. */
  available?: boolean;
  price?: number | null;
  sizes?: { id: SizeId; enabled?: boolean; price?: number | null }[];
}

/** One of the best sellers — `GET /owner/top-sellers`. `reason: 'pick'` is the system's random pick while too little has sold. */
export interface TopSeller {
  id: string;
  name: string;
  category: MenuCategory;
  imageUrl: string;
  price: number;
  sizes: { id: SizeId; label: string; price: number; default: boolean }[];
  sold: number;
  reason: 'top' | 'pick';
}
