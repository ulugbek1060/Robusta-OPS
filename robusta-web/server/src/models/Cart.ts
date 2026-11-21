import { Schema, model, type InferSchemaType } from 'mongoose';
import { DAY_MS } from '../lib/time.js';

/**
 * Only ids, sizes and quantities are stored. Names and prices are looked up from the
 * menu every time the cart is read, so a price change or a sold-out item is
 * never hidden behind a stale copy.
 */
const cartLineSchema = new Schema(
  {
    // 'product' for a shelf product (docs/products.md); absent = a menu item.
    kind: { type: String, enum: ['menu', 'product'] },
    // Menu lines only.
    menuItemId: { type: String },
    qty: { type: Number, required: true, min: 1 },
    // 's' | 'm' | 'l' for an item sold in sizes; absent for a one-price item.
    sizeId: { type: String },
    // Product lines only.
    productId: { type: String },
    variantId: { type: String },
    grind: { type: String },
  },
  { _id: false }
);

const cartSchema = new Schema(
  {
    // One cart per shopper. Despite the name this holds either an app account
    // id or a guest id; both are UUIDs, so they cannot collide. (The field keeps
    // its name because renaming it would strand the unique index on existing data.)
    customerId: { type: String, required: true, unique: true },
    // A cart belongs to a single branch — an order is a ticket at one filial.
    // It is chosen on the cart screen, so it is null until then; an order
    // cannot be placed without it.
    branchId: { type: String, default: null },
    lines: { type: [cartLineSchema], default: [] },
    updatedAt: { type: Date, required: true, default: () => new Date() },
    // Set on guest carts only, so an abandoned one cleans itself up. Carts of
    // signed-in customers have no such field and never expire.
    expiresAt: { type: Date },
  },
  { versionKey: false }
);

cartSchema.index({ expiresAt: 1 }, { expireAfterSeconds: 0 });

/** How long an untouched guest cart is kept; every edit pushes it out again. */
export const GUEST_CART_TTL_MS = 30 * DAY_MS;

export type CartDoc = InferSchemaType<typeof cartSchema>;

export const Cart = model('Cart', cartSchema);
