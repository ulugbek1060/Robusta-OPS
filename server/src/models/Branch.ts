import { Schema, model, type InferSchemaType } from 'mongoose';
import mongoosePaginate from 'mongoose-paginate-v2';

/**
 * A filial — one physical shop. Every order, customer and worker belongs to
 * exactly one: each branch keeps its own loyalty balances and runs its own
 * queue. The menu is chain-wide (see MenuItem); what a branch sells differently
 * — items it does not stock, its own prices — lives in BranchMenuItem.
 */
const branchSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    name: { type: String, required: true },
    // Optional, and deliberately NOT `required` — Mongoose counts an empty
    // string as missing for a required String, so a branch saved without an
    // address would fail validation instead of taking the default.
    address: { type: String, default: '' },
    phone: { type: String, default: '' },
    // Where the shop physically is. Optional, and only ever stored as a pair —
    // half a coordinate cannot be put on a map.
    lat: { type: Number, min: -90, max: 90 },
    lng: { type: Number, min: -180, max: 180 },
    opensAt: { type: String, required: true, default: '07:00' },
    closesAt: { type: String, required: true, default: '21:00' },
    isOpen: { type: Boolean, required: true, default: true },
    // The branch's face in the app: a square logo, a wide background photo
    // (both paths under /uploads, set by the upload routes) and a short bio.
    logoUrl: { type: String, default: '' },
    coverUrl: { type: String, default: '' },
    bio: { type: String, default: '', maxlength: 500 },
    // Inactive: hidden from the customer app (list, branch page, cart, new
    // orders), e.g. while it is being renovated. Unlike archiving, staff can
    // still sign in and the branch keeps everything. The owner switches it.
    active: { type: Boolean, default: true },
    // Archived branches stay on file so their order history keeps resolving,
    // but nobody can sign in to them any more.
    archived: { type: Boolean, default: false },
    createdAt: { type: Date, default: () => new Date() },
  },
  { versionKey: false }
);

export type BranchDoc = InferSchemaType<typeof branchSchema>;

branchSchema.plugin(mongoosePaginate);

export const Branch = model('Branch', branchSchema);
