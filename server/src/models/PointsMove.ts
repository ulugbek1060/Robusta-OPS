import { Schema, model, type InferSchemaType } from 'mongoose';
import mongoosePaginate from 'mongoose-paginate-v2';

/**
 * Every change to a customer's loyalty balance (docs/loyalty-points.md). Nothing
 * changes `Customer.loyaltyPoints` without writing one of these (lib/points.ts),
 * so the moves of a customer always add up to their balance.
 *
 * Stage 1 writes `opening`, `earn` and `manual`; the others arrive with
 * redeeming, bonuses and expiry.
 */
export const POINTS_REASONS = ['opening', 'earn', 'manual', 'redeem', 'refund', 'signup', 'birthday', 'expire'] as const;
export type PointsReason = (typeof POINTS_REASONS)[number];

const pointsMoveSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    branchId: { type: String, required: true },
    customerId: { type: String, required: true },
    // Snapshot, so the history still reads after a rename.
    customerName: { type: String, default: '' },
    delta: { type: Number, required: true },
    // The balance right after this move.
    balanceAfter: { type: Number, required: true },
    reason: { type: String, enum: POINTS_REASONS, required: true },
    orderId: { type: String },
    // The rule a ticket earned under, so changing the settings later does not
    // rewrite what an old ticket was worth.
    rule: { type: { earnPer: Number, _id: false }, default: undefined },
    // A worker id, 'owner' or 'system'.
    by: { type: String, default: '' },
    byName: { type: String, default: '' },
    note: { type: String, default: '' },
    at: { type: Date, default: () => new Date() },
  },
  { versionKey: false }
);

pointsMoveSchema.index({ branchId: 1, customerId: 1, at: -1 });
pointsMoveSchema.index({ branchId: 1, at: -1 });
pointsMoveSchema.index({ at: -1 });
pointsMoveSchema.index({ reason: 1, at: 1 });
pointsMoveSchema.plugin(mongoosePaginate);

export type PointsMoveDoc = InferSchemaType<typeof pointsMoveSchema>;

export const PointsMove = model('PointsMove', pointsMoveSchema);
