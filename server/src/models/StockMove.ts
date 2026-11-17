import { Schema, model, type InferSchemaType } from 'mongoose';
import mongoosePaginate from 'mongoose-paginate-v2';

/**
 * Every change to a branch's shelf count, with who made it and why. Nothing
 * edits `BranchStock.qty` without writing one of these (lib/stock.ts).
 */
export const STOCK_REASONS = ['receive', 'sale', 'return', 'writeoff', 'adjust', 'cost_fix'] as const;
export type StockReason = (typeof STOCK_REASONS)[number];

const stockMoveSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    branchId: { type: String, required: true },
    productId: { type: String, required: true },
    variantId: { type: String, required: true },
    // Snapshot, so the history still reads after a rename or archive.
    productName: { type: String, default: '' },
    variantLabel: { type: String, default: '' },
    delta: { type: Number, required: true },
    // The shelf count right after this move.
    qtyAfter: { type: Number, required: true },
    reason: { type: String, enum: STOCK_REASONS, required: true },
    orderId: { type: String },
    // docs/shop-cost-and-reports.md. Cost of one unit: the receipt's price on
    // `receive`, the average cost at the time otherwise; null = not known.
    unitCost: { type: Number, default: null },
    // unitCost × delta, signed like delta (a sale is negative).
    costTotal: { type: Number, default: null },
    // Sales and returns: the unit price the customer paid, and the ticket's channel.
    unitPrice: { type: Number },
    channel: { type: String },
    // Receipts: who delivered, and the delivery note's number.
    supplier: { type: String, default: '' },
    invoiceNo: { type: String, default: '' },
    // A worker id, or 'owner'.
    by: { type: String, default: '' },
    byName: { type: String, default: '' },
    note: { type: String, default: '' },
    at: { type: Date, default: () => new Date() },
  },
  { versionKey: false }
);

stockMoveSchema.index({ branchId: 1, at: -1 });
stockMoveSchema.index({ productId: 1, at: -1 });
// Reports scan a date range, sometimes for one product.
stockMoveSchema.index({ at: 1, branchId: 1 });
stockMoveSchema.index({ productId: 1, variantId: 1, at: 1 });
stockMoveSchema.plugin(mongoosePaginate);

export type StockMoveDoc = InferSchemaType<typeof stockMoveSchema>;

export const StockMove = model('StockMove', stockMoveSchema);
