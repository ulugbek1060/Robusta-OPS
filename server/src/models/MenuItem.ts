import { Schema, model, type InferSchemaType } from 'mongoose';
import mongoosePaginate from 'mongoose-paginate-v2';
import { SIZE_IDS } from '../lib/sizes.js';

export const MENU_CATEGORIES = ['Coffee', 'Tea', 'Pastry', 'Food', 'Other'] as const;
export const ROAST_LEVELS = ['Light', 'Medium', 'Dark'] as const;

/** One line of the recipe. `amount` is free text — "30 ml", "2 shots", "a pinch". */
const ingredientSchema = new Schema(
  {
    name: { type: String, required: true },
    amount: { type: String, default: '' },
  },
  { _id: false }
);

/**
 * One of the fixed sizes S, M, L (see lib/sizes.ts). Switched on and off from
 * the admin panel; a size that is off keeps its price for when it comes back.
 */
const sizeSchema = new Schema(
  {
    id: { type: String, enum: SIZE_IDS, required: true },
    enabled: { type: Boolean, default: false },
    // The full price of this size, not a difference from another.
    price: { type: Number, min: 0, default: 0 },
    volumeMl: { type: Number, min: 0 },
  },
  { _id: false }
);

/**
 * The menu: chain items (`branchId: null`), managed by the owner and served by
 * every filial, and branch items (`branchId` set), which one branch added for
 * itself and only it sells and edits (docs/branch-menu.md).
 */
const menuItemSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    name: { type: String, required: true },
    category: { type: String, enum: MENU_CATEGORIES, required: true, default: 'Coffee' },
    // The item's price — with sizes on, always the default size's price
    // (kept in step by the menu controller), so lists show one number.
    price: { type: Number, required: true },
    sizes: { type: [sizeSchema], default: [] },
    description: { type: String, default: '' },
    // Coffee detail. All optional — a pastry has no roast, and an item entered
    // in a hurry should still save.
    roast: { type: String, enum: [...ROAST_LEVELS, ''], default: '' },
    origin: { type: String, default: '' },
    caffeineMg: { type: Number, min: 0 },
    calories: { type: Number, min: 0 },
    prepMinutes: { type: Number, min: 0 },
    ingredients: { type: [ingredientSchema], default: [] },
    // A path under /uploads served by this API, set by the image upload route.
    imageUrl: { type: String, default: '' },
    available: { type: Boolean, required: true, default: true },
    // The branch that owns the item; null (or absent) = a chain item.
    branchId: { type: String, default: null, index: true },
    archived: { type: Boolean, default: false },
  },
  { versionKey: false }
);

export type MenuItemDoc = InferSchemaType<typeof menuItemSchema>;

menuItemSchema.plugin(mongoosePaginate);

export const MenuItem = model('MenuItem', menuItemSchema);
