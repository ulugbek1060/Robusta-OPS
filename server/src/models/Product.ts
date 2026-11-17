import { Schema, model, type InferSchemaType } from 'mongoose';
import mongoosePaginate from 'mongoose-paginate-v2';
import { GRIND_IDS } from '../lib/grind.js';
import { ROAST_LEVELS } from './MenuItem.js';

/**
 * Packaged goods sold from the shelf (docs/products.md): beans, ground coffee,
 * drip bags, capsules. Unlike a menu item nobody makes them per order, and
 * every branch holds a counted stock of each variant (BranchStock).
 */
export const PRODUCT_CATEGORIES = ['beans', 'ground', 'drip', 'capsules', 'instant', 'accessories'] as const;
export type ProductCategory = (typeof PRODUCT_CATEGORIES)[number];

export const PROCESS_METHODS = ['washed', 'natural', 'honey', 'anaerobic'] as const;

/** One way the product is packed: 250 g, 1 kg, a box of 10. Each has its own price and stock. */
const variantSchema = new Schema(
  {
    id: { type: String, required: true },
    label: { type: String, required: true },
    weightG: { type: Number, min: 0 },
    // The full chain price of this variant, in sum.
    price: { type: Number, required: true, min: 0 },
    // A guess at what one unit costs, to pre-fill the receive form; the real
    // cost comes from each receipt (BranchStock.avgCost). Owner only.
    defaultCost: { type: Number, min: 0, default: null },
    sku: { type: String, default: '' },
    barcode: { type: String, default: '' },
    enabled: { type: Boolean, default: true },
  },
  { _id: false }
);

const productSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    name: { type: String, required: true },
    category: { type: String, enum: PRODUCT_CATEGORIES, required: true, default: 'beans' },
    description: { type: String, default: '' },
    // Paths under /uploads; the first is the main photo.
    imageUrls: { type: [String], default: [] },
    origin: { type: String, default: '' },
    process: { type: String, enum: [...PROCESS_METHODS, ''], default: '' },
    roast: { type: String, enum: [...ROAST_LEVELS, ''], default: '' },
    arabicaPercent: { type: Number, min: 0, max: 100 },
    tasteNotes: { type: [String], default: [] },
    scaScore: { type: Number, min: 0, max: 100 },
    // The grinds a customer may ask for. Only meaningful on `beans`.
    grindOptions: { type: [{ type: String, enum: GRIND_IDS }], default: [] },
    variants: { type: [variantSchema], default: [] },
    // Fiscal codes for receipts (RISKS.md 7.1). Owner-only, never sent to the app.
    ikpuCode: { type: String, default: '' },
    packageCode: { type: String, default: '' },
    active: { type: Boolean, default: true },
    archived: { type: Boolean, default: false },
    createdAt: { type: Date, default: () => new Date() },
  },
  { versionKey: false }
);

productSchema.index({ 'variants.barcode': 1 });
productSchema.plugin(mongoosePaginate);

export type ProductDoc = InferSchemaType<typeof productSchema>;
export type VariantDoc = ProductDoc['variants'][number];

export const Product = model('Product', productSchema);
