import { Schema, model, type InferSchemaType } from 'mongoose';

/**
 * How many of one product variant a branch has on the shelf (lib/stock.ts).
 * No document means the branch has none — unlike BranchMenuItem, where no
 * document means "as the chain".
 */
const branchStockSchema = new Schema(
  {
    branchId: { type: String, required: true },
    productId: { type: String, required: true },
    variantId: { type: String, required: true },
    // Units physically on the shelf.
    qty: { type: Number, required: true, default: 0, min: 0 },
    // Units promised to accepted app orders that have not been handed over yet.
    reserved: { type: Number, required: true, default: 0, min: 0 },
    // The branch's own price; null = the chain price. Set by the owner only.
    price: { type: Number, min: 0, default: null },
    // What one unit cost on average (weighted by every receipt), in sum; null
    // until a receipt with a price (docs/shop-cost-and-reports.md). Owner and
    // managers only — never sent to baristas or the app.
    avgCost: { type: Number, min: 0, default: null },
    // false: the owner does not sell this variant at the branch.
    listed: { type: Boolean, default: true },
    updatedAt: { type: Date, default: () => new Date() },
  },
  { versionKey: false }
);

branchStockSchema.index({ branchId: 1, productId: 1, variantId: 1 }, { unique: true });
branchStockSchema.index({ productId: 1 });

export type BranchStockDoc = InferSchemaType<typeof branchStockSchema>;

export const BranchStock = model('BranchStock', branchStockSchema);
