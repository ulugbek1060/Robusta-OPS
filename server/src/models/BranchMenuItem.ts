import { Schema, model, type InferSchemaType } from 'mongoose';
import { SIZE_IDS } from '../lib/sizes.js';

/** One size as a branch sells it differently: switched off here, or its own price. */
const branchSizeSchema = new Schema(
  {
    id: { type: String, enum: SIZE_IDS, required: true },
    // false: this size is not sold at the branch even though the chain sells it.
    enabled: { type: Boolean, default: true },
    // The branch's own full price for this size; null = the chain price.
    price: { type: Number, min: 0, default: null },
  },
  { _id: false }
);

/**
 * How one branch sells one chain menu item differently (lib/branchMenu.ts).
 * Stored only when something differs: no document means "as the chain".
 */
const branchMenuItemSchema = new Schema(
  {
    branchId: { type: String, required: true },
    menuItemId: { type: String, required: true },
    // false: the branch does not sell this item at all.
    listed: { type: Boolean, default: true },
    // false: the branch's staff switched the item off here (sold out, …). The
    // owner's `listed` is a different switch: the branch cannot undo that one.
    available: { type: Boolean, default: true },
    // A one-price item's price at this branch; null = the chain price.
    price: { type: Number, min: 0, default: null },
    sizes: { type: [branchSizeSchema], default: [] },
    updatedAt: { type: Date, default: () => new Date() },
  },
  { versionKey: false }
);

branchMenuItemSchema.index({ branchId: 1, menuItemId: 1 }, { unique: true });
branchMenuItemSchema.index({ menuItemId: 1 });

export type BranchMenuItemDoc = InferSchemaType<typeof branchMenuItemSchema>;

export const BranchMenuItem = model('BranchMenuItem', branchMenuItemSchema);
