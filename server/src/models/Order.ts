import { Schema, model, type InferSchemaType } from 'mongoose';
import mongoosePaginate from 'mongoose-paginate-v2';
import { CANCEL_REASONS, CHANNELS } from '../config/orders.js';
import { PICKUP_MODES } from '../lib/pickup.js';

/**
 * `pending` is a mobile-app ticket waiting for staff to accept it (see
 * `ORDER_ACCEPT_WINDOW_MS`). Accepting moves it to `new`; declining it, or
 * leaving it too long, cancels it. Counter tickets start at `new`.
 */
export const ORDER_STATUSES = ['pending', 'new', 'ready', 'completed', 'cancelled'] as const;
export type OrderStatus = (typeof ORDER_STATUSES)[number];

/** The size a line was sold in, as it read when the ticket was placed. */
const orderLineSizeSchema = new Schema(
  {
    id: { type: String, required: true },
    label: { type: String, required: true },
    volumeMl: { type: Number },
  },
  { _id: false }
);

/** A shelf product's variant and grind, as they read when the ticket was placed. */
const orderLineVariantSchema = new Schema(
  {
    id: { type: String, required: true },
    label: { type: String, required: true },
    weightG: { type: Number },
  },
  { _id: false }
);

const orderLineGrindSchema = new Schema(
  {
    id: { type: String, required: true },
    label: { type: String, required: true },
  },
  { _id: false }
);

const orderLineSchema = new Schema(
  {
    // 'product' for a shelf product (docs/products.md); absent on drinks and
    // on every ticket from before the shop existed.
    kind: { type: String, enum: ['menu', 'product'] },
    // The menu item's id — or, on a product line, the product's id again, so
    // older clients and reports that only know `menuItemId` keep working.
    menuItemId: { type: String, required: true },
    productId: { type: String },
    name: { type: String, required: true },
    qty: { type: Number, required: true, min: 1 },
    // Price snapshot at the moment the ticket was placed — a later menu price
    // change never reaches an already-placed ticket.
    price: { type: Number, required: true },
    // Absent on one-price items and on tickets from before sizes existed.
    size: { type: orderLineSizeSchema, required: false },
    variant: { type: orderLineVariantSchema, required: false },
    grind: { type: orderLineGrindSchema, required: false },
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
    // Pending tickets only: when the offer to the branch runs out. Removed on accept.
    acceptBy: { type: Date },
    acceptedAt: { type: Date },
    // App orders: when the customer collects it. 'asap' = made straight away;
    // 'scheduled' = ready for a time they chose. `pickupAt` is when it should
    // be ready either way (lib/pickup.ts). Absent on counter tickets.
    pickupMode: { type: String, enum: PICKUP_MODES },
    pickupAt: { type: Date },
    // Set with status 'cancelled', so the customer can be told why.
    cancelReason: { type: String, enum: CANCEL_REASONS },
    // What the ticket's product lines did to the branch's shelf (lib/stock.ts):
    // 'reserved' once an app ticket is accepted, 'consumed' once the goods left
    // the shelf. Absent when it has no product lines or the hold was released.
    stock: { type: String, enum: ['reserved', 'consumed'] },
  },
  { versionKey: false }
);

export type OrderDoc = InferSchemaType<typeof orderSchema>;

// Order history grows without bound, so every list route pages through it.
orderSchema.plugin(mongoosePaginate);
// The expiry sweep looks for pending tickets whose time is up.
orderSchema.index({ status: 1, acceptBy: 1 });
// Branch lists: history newest-first, the live board's open queue, and a
// customer's own tickets (their stats on the Customers page).
orderSchema.index({ branchId: 1, placedAt: -1, _id: -1 });
orderSchema.index({ branchId: 1, status: 1 });
orderSchema.index({ branchId: 1, completedAt: -1 });
orderSchema.index({ branchId: 1, customerId: 1, placedAt: -1 });

export const Order = model('Order', orderSchema);
