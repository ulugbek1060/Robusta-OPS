import { Schema, model } from 'mongoose';

/**
 * The chain's loyalty rules, edited by the owner (docs/loyalty-points.md). One
 * document, `_id: 'chain'`. Until it exists the defaults in lib/points.ts
 * apply, which are the rule the shop always had: 1 point per 1 000 sum.
 *
 * Redeeming, tiers and bonuses add their fields in later stages.
 */
const loyaltySettingsSchema = new Schema(
  {
    _id: { type: String, default: 'chain' },
    // Off: nothing is earned; balances stay as they are.
    enabled: { type: Boolean, default: true },
    // How many sum buy one point.
    earnPer: { type: Number, default: 1000 },
    updatedAt: { type: Date, default: () => new Date() },
    updatedBy: { type: String, default: '' },
  },
  { versionKey: false }
);

export const LoyaltySettings = model('LoyaltySettings', loyaltySettingsSchema);
