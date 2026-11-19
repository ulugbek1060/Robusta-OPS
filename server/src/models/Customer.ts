import { Schema, model, type InferSchemaType } from 'mongoose';
import mongoosePaginate from 'mongoose-paginate-v2';

const customerSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    branchId: { type: String, required: true, index: true },
    name: { type: String, required: true },
    phone: { type: String, required: true },
    email: { type: String, default: '' },
    // Running total, credited when a ticket completes (spec: 1 point per unit spent)
    // and adjusted directly from the Loyalty screen.
    loyaltyPoints: { type: Number, required: true, default: 0 },
    createdAt: { type: Date, default: () => new Date() },
  },
  { versionKey: false }
);

export type CustomerDoc = InferSchemaType<typeof customerSchema>;

// Branches are independent, so the same phone number is a separate customer
// with a separate loyalty balance at each one. Uniqueness is therefore on the
// pair, not on the number alone.
customerSchema.index({ branchId: 1, phone: 1 }, { unique: true });
// The customer list by name, and the loyalty view by balance.
customerSchema.index({ branchId: 1, name: 1 });
customerSchema.index({ branchId: 1, loyaltyPoints: -1 });

customerSchema.plugin(mongoosePaginate);

export const Customer = model('Customer', customerSchema);
