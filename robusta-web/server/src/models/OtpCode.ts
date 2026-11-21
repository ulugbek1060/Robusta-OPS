import { Schema, model } from 'mongoose';

/**
 * The one-time sign-in code for a phone number. There is at most one row per
 * phone: requesting a new code overwrites the old one.
 *
 * The row outlives the code on purpose. `sentAt` is the history the resend
 * limits are computed from, so it has to survive a code being used or expiring.
 * A TTL on `purgeAt` clears the row once that history is an hour stale.
 */
const otpCodeSchema = new Schema(
  {
    phone: { type: String, required: true, unique: true },
    // HMAC of the code, never the code itself. `null` once it has been used.
    codeHash: { type: String, default: null },
    // What the code was sent for. A sign-in code cannot delete an account and
    // a deletion code cannot sign in. Rows from before this field are sign-in.
    purpose: { type: String, enum: ['login', 'delete'], default: 'login' },
    expiresAt: { type: Date, required: true },
    // Wrong (and right) guesses spent on the current code.
    attempts: { type: Number, required: true, default: 0 },
    // When codes were sent to this phone within the last hour.
    sentAt: { type: [{ type: Date }], default: [] },
    purgeAt: { type: Date, required: true },
  },
  { versionKey: false }
);

otpCodeSchema.index({ purgeAt: 1 }, { expireAfterSeconds: 0 });

export type OtpPurpose = 'login' | 'delete';

export const OtpCode = model('OtpCode', otpCodeSchema);
