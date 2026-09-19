import { Schema, model, type InferSchemaType } from 'mongoose';
import mongoosePaginate from 'mongoose-paginate-v2';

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
 * The menu is chain-wide: one catalogue that every filial serves, managed by
 * the owner. It deliberately carries no `branchId` — an item added here shows
 * up at every branch at once.
 */
const menuItemSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    name: { type: String, required: true },
    category: { type: String, enum: MENU_CATEGORIES, required: true, default: 'Coffee' },
    price: { type: Number, required: true },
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
    archived: { type: Boolean, default: false },
  },
  { versionKey: false }
);

export type MenuItemDoc = InferSchemaType<typeof menuItemSchema>;

menuItemSchema.plugin(mongoosePaginate);

export const MenuItem = model('MenuItem', menuItemSchema);
