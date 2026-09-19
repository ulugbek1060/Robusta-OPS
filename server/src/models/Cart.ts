import { Schema, model, type InferSchemaType } from 'mongoose';

/**
 * Only ids and quantities are stored. Names and prices are looked up from the
 * menu every time the cart is read, so a price change or a sold-out item is
 * never hidden behind a stale copy.
 */
const cartLineSchema = new Schema(
  {
    menuItemId: { type: String, required: true },
    qty: { type: Number, required: true, min: 1 },
  },
  { _id: false }
);

const cartSchema = new Schema(
  {
    // One cart per app customer, and it belongs to a single branch — an order
    // is a ticket at one filial.
    customerId: { type: String, required: true, unique: true },
    branchId: { type: String, required: true },
    lines: { type: [cartLineSchema], default: [] },
    updatedAt: { type: Date, required: true, default: () => new Date() },
  },
  { versionKey: false }
);

export type CartDoc = InferSchemaType<typeof cartSchema>;

export const Cart = model('Cart', cartSchema);
