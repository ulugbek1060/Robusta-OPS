import { Schema, model, type InferSchemaType } from 'mongoose';

export const GENDERS = ['male', 'female', 'other'] as const;

/**
 * A mobile-app account. Unlike `Customer` (one record per phone *per branch*,
 * holding that branch's loyalty balance), this is one chain-wide identity: the
 * person who signs in to the app, whichever filial they order from.
 *
 * The two are joined by phone number when an order is placed — see
 * `placeOrder` — so branch loyalty keeps working exactly as it does today.
 */
const appCustomerSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    // Digits only, the same canonical form as `normalizePhone`.
    phone: { type: String, required: true, unique: true },
    // Empty until the person fills in the profile screen that follows their
    // first verification. `profileComplete` is derived from it.
    fullName: { type: String, default: '' },
    // 'YYYY-MM-DD', or '' when not given. A plain string, not a Date, so a
    // birthday never shifts a day across time zones.
    birthDate: { type: String, default: '' },
    gender: { type: String, enum: [...GENDERS, ''], default: '' },
    email: { type: String, default: '' },
    preferredBranchId: { type: String, default: '' },
    // Bumped on logout. Tokens carry the version they were issued at, so a
    // bump revokes every token that was issued before it.
    tokenVersion: { type: Number, required: true, default: 0 },
    createdAt: { type: Date, default: () => new Date() },
  },
  { versionKey: false }
);

export type AppCustomerDoc = InferSchemaType<typeof appCustomerSchema>;

export const AppCustomer = model('AppCustomer', appCustomerSchema);
