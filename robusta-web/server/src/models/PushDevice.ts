import { Schema, model, type InferSchemaType } from 'mongoose';
import { DEFAULT_LANG, LANGS } from '../lib/i18n.js';

/**
 * One installed copy of the mobile app that can receive push notifications.
 * The app registers its FCM token here at launch and whenever Firebase rotates
 * it; one token per device, overwritten each time.
 *
 * A device belongs to whoever is using the app on it: a signed-in account or a
 * guest. Guests have no database row, so their devices are kept here by guest id
 * and move to the account when that guest signs in.
 */
const pushDeviceSchema = new Schema(
  {
    // Random id the app generates on first launch and keeps.
    deviceId: { type: String, required: true, unique: true },
    token: { type: String, required: true, index: true },
    platform: { type: String, enum: ['android', 'ios'], required: true },
    // The app's language, so the order-status pushes for this device are
    // written in it. Sent with the token; rows from before this field read as English.
    lang: { type: String, enum: LANGS, default: DEFAULT_LANG },
    ownerKind: { type: String, enum: ['customer', 'guest'], required: true },
    // AppCustomer.id or the guest id — the same ids orders carry.
    ownerId: { type: String, required: true },
    updatedAt: { type: Date, required: true, default: () => new Date() },
    // Guest devices only, matching the guest token's lifetime; re-registering refreshes it.
    expiresAt: { type: Date },
  },
  { versionKey: false }
);

pushDeviceSchema.index({ ownerKind: 1, ownerId: 1 });
pushDeviceSchema.index({ expiresAt: 1 }, { expireAfterSeconds: 0 });

export type PushDeviceDoc = InferSchemaType<typeof pushDeviceSchema>;

export const PushDevice = model('PushDevice', pushDeviceSchema);
