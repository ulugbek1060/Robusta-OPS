import { Schema, model, type InferSchemaType } from 'mongoose';
import mongoosePaginate from 'mongoose-paginate-v2';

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
    // Both empty until the person fills in the profile screen that follows
    // their first verification. `profileComplete` is derived from them.
    fullName: { type: String, default: '' },
    // 'YYYY-MM-DD'. A plain string, not a Date, so a birthday never shifts a
    // day across time zones.
    birthDate: { type: String, default: '' },
    // Bumped on logout. Tokens carry the version they were issued at, so a
    // bump revokes every token that was issued before it.
    tokenVersion: { type: Number, required: true, default: 0 },
    // Frozen by the owner: signed out everywhere and refused at sign-in until
    // unfrozen. The person can still delete the account (/delete-account).
    frozen: { type: Boolean, default: false },
    frozenAt: { type: Date },
    frozenReason: { type: String, default: '' },
    frozenBy: { type: String, default: '' },
    createdAt: { type: Date, default: () => new Date() },
  },
  { versionKey: false }
);

appCustomerSchema.index({ createdAt: -1 });
appCustomerSchema.plugin(mongoosePaginate);

export type AppCustomerDoc = InferSchemaType<typeof appCustomerSchema>;

/** The profile screen asks for exactly these; ordering waits until both are set. */
export function isProfileComplete(c: Pick<AppCustomerDoc, 'fullName' | 'birthDate'>): boolean {
  return Boolean(c.fullName && c.birthDate);
}

export const AppCustomer = model('AppCustomer', appCustomerSchema);
