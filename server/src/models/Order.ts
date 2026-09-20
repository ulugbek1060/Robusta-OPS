import { Schema, model, type InferSchemaType } from 'mongoose';
import mongoosePaginate from 'mongoose-paginate-v2';
import { CHANNELS } from '../config/orders.js';

export const ORDER_STATUSES = ['new', 'ready', 'completed', 'cancelled'] as const;

const orderLineSchema = new Schema(
  {
    menuItemId: { type: String, required: true },
    name: { type: String, required: true },
    qty: { type: Number, required: true, min: 1 },
    // Price snapshot at the moment the ticket was placed — a later menu price
    // change never reaches an already-placed ticket.
    price: { type: Number, required: true },
  },
  { _id: false }
);

const orderSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    branchId: { type: String, required: true, index: true },
    channel: { type: String, enum: CHANNELS, required: true },
    customerId: { type: String },
    // Set only on tickets placed from the mobile app: the chain-wide app
    // account, so the customer can list their own orders across branches.
    // `customerId` above stays the branch's loyalty record.
    appCustomerId: { type: String, index: true },
    // Set instead of appCustomerId on tickets placed in guest mode. It moves to
    // appCustomerId if that guest later signs in.
    guestId: { type: String, index: true },
    customerName: { type: String, required: true },
    customerPhone: { type: String, default: '' },
    note: { type: String, default: '' },
    status: { type: String, enum: ORDER_STATUSES, default: 'new' },
    lines: { type: [orderLineSchema], required: true },
    total: { type: Number, required: true },
    placedAt: { type: Date, default: () => new Date() },
    readyAt: { type: Date },
    completedAt: { type: Date },
  },
  { versionKey: false }
);

export type OrderDoc = InferSchemaType<typeof orderSchema>;

// Order history grows without bound, so every list route pages through it.
orderSchema.plugin(mongoosePaginate);

export const Order = model('Order', orderSchema);
