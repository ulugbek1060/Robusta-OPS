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
  /** Owner's guess at one unit's cost, to pre-fill receipts (docs/shop-cost-and-reports.md). */
  defaultCost?: number | null;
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
  /** Owner and managers only: average cost of one unit, and what the shelf is worth. */
  avgCost?: number | null;
  stockValue?: number | null;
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
  avgCost?: number | null;
}

export type StockReason = 'receive' | 'sale' | 'return' | 'writeoff' | 'adjust' | 'cost_fix';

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
  /** Owner and managers only. */
  unitCost?: number | null;
  costTotal?: number | null;
  unitPrice?: number;
  channel?: string;
  supplier?: string;
  invoiceNo?: string;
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

/* — reports (docs/shop-cost-and-reports.md) — */

export type GroupBy = 'variant' | 'product' | 'category' | 'branch';

export interface TurnoverFigures {
  opening: number;
  received: number;
  sold: number;
  returned: number;
  writtenOff: number;
  adjusted: number;
  closing: number;
  revenue: number;
  cost: number;
  knownRevenue: number;
  unknownCostUnits: number;
  receivedCost: number;
  writeOffCost: number;
  stockValue: number | null;
  grossProfit: number;
  markupPct: number | null;
  sellThroughPct: number | null;
  daysOfStock: number | null;
}

export interface TurnoverRow extends TurnoverFigures {
  productId?: string;
  variantId?: string;
  branchId?: string;
  name?: string;
  variant?: string;
  category?: string;
}

export interface TurnoverReport {
  from: string;
  to: string;
  days: number;
  groupBy: GroupBy;
  rows: TurnoverRow[];
  totals: TurnoverFigures;
  warnings: { branchId: string; productId: string; variantId: string; expected: number; actual: number }[];
}

export interface ShopKpis {
  revenue: number;
  cost: number;
  grossProfit: number;
  markupPct: number | null;
  units: number;
  orders: number;
  avgTicket: number;
  writeOffValue: number;
  shortageValue: number;
  unknownCostUnits: number;
}

export interface Money4 {
  revenue: number;
  cost: number;
  grossProfit: number;
  units: number;
}

export interface ShelfLine {
  branchId: string;
  branch: string;
  productId: string;
  variantId: string;
  name: string;
  variant: string;
  qty: number;
  sold: number;
  daysOfStock: number | null;
  stockValue: number | null;
}

export interface ShopStats {
  from: string;
  to: string;
  days: number;
  bucket: 'day' | 'week';
  kpis: ShopKpis & { stockValue: number; stockUnits: number; stockUnitsWithoutCost: number };
  prevKpis: ShopKpis & { from: string; to: string };
  series: ({ date: string } & Money4)[];
  byCategory: ({ category: string } & Money4)[];
  byChannel: ({ channel: string } & Money4)[];
  byBranch: ({ branchId: string; name: string } & Money4)[];
  topSold: ({ productId: string; variantId: string; name: string; variant: string } & Money4)[];
  topProfit: ({ productId: string; variantId: string; name: string; variant: string } & Money4)[];
  slowMovers: ShelfLine[];
  runningOut: ShelfLine[];
  writeoffs: { productId: string; variantId: string; name: string; variant: string; units: number; value: number; notes: string[] }[];
}

export interface ReportQuery {
  from?: string;
  to?: string;
  branchId?: string;
  category?: string;
  groupBy?: GroupBy;
}
