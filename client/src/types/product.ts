/** The shop's shelf goods (docs/products.md). */
export const PRODUCT_CATEGORIES = ['beans', 'ground', 'drip', 'capsules', 'instant', 'accessories'] as const;
export type ProductCategory = (typeof PRODUCT_CATEGORIES)[number];

export const PROCESS_METHODS = ['washed', 'natural', 'honey', 'anaerobic'] as const;
export type ProcessMethod = (typeof PROCESS_METHODS)[number];

export const GRIND_IDS = ['whole', 'espresso', 'moka', 'filter', 'french_press', 'turka'] as const;
export type GrindId = (typeof GRIND_IDS)[number];

export interface StockTotals {
  qty: number;
  reserved: number;
  free: number;
}

export interface ProductVariant {
  id: string;
  label: string;
  weightG?: number;
  price: number;
  sku: string;
  barcode: string;
  enabled: boolean;
  /** Owner lists: units across every branch. */
  stock?: StockTotals;
}

export interface Product {
  id: string;
  name: string;
  category: ProductCategory;
  description: string;
  imageUrls: string[];
  origin: string;
  process: ProcessMethod | '';
  roast: 'Light' | 'Medium' | 'Dark' | '';
  arabicaPercent?: number;
  tasteNotes: string[];
  scaScore?: number;
  grindOptions: GrindId[];
  variants: ProductVariant[];
  ikpuCode: string;
  packageCode: string;
  active: boolean;
  archived: boolean;
}

/** A variant as one branch has it (the branch panel's shelf). */
export interface ShelfVariant extends ProductVariant {
  listed: boolean;
  qty: number;
  reserved: number;
  free: number;
  low: boolean;
}

export interface ShelfProduct extends Omit<Product, 'variants' | 'ikpuCode' | 'packageCode'> {
  variants: ShelfVariant[];
}

export interface StockRow {
  branchId: string;
  productId: string;
  variantId: string;
  qty: number;
  reserved: number;
  free: number;
  price: number | null;
  listed: boolean;
}

export interface StockMatrix {
  branches: { id: string; name: string }[];
  products: Pick<Product, 'id' | 'name' | 'category' | 'variants' | 'imageUrls' | 'active'>[];
  rows: StockRow[];
}

export type StockReason = 'receive' | 'sale' | 'return' | 'writeoff' | 'adjust';

export interface StockMove {
  id: string;
  branchId: string;
  productId: string;
  variantId: string;
  productName: string;
  variantLabel: string;
  delta: number;
  qtyAfter: number;
  reason: StockReason;
  orderId?: string;
  by: string;
  byName: string;
  note: string;
  at: string;
}

export interface ProductPayload {
  name: string;
  category: ProductCategory;
  description: string;
  origin: string;
  process: ProcessMethod | '';
  roast: Product['roast'];
  arabicaPercent: number | null;
  scaScore: number | null;
  tasteNotes: string[];
  grindOptions: GrindId[];
  variants: Partial<ProductVariant>[];
  ikpuCode: string;
  packageCode: string;
  active: boolean;
}
