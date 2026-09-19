export const MENU_CATEGORIES = ['Coffee', 'Tea', 'Pastry', 'Food', 'Other'] as const;
export type MenuCategory = (typeof MENU_CATEGORIES)[number];

export const ROAST_LEVELS = ['Light', 'Medium', 'Dark'] as const;
export type RoastLevel = (typeof ROAST_LEVELS)[number];

/** One line of the recipe. `amount` is free text — "30 ml", "2 shots". */
export interface Ingredient {
  name: string;
  amount: string;
}

/**
 * One chain-wide catalogue — an item here is on the menu at every branch, so
 * there is no `branchId`.
 */
export interface MenuItem {
  id: string;
  name: string;
  category: MenuCategory;
  price: number;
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
  available: boolean;
  archived?: boolean;
}
