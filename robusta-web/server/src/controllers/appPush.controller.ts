import type { Request, Response } from 'express';
import { PushDevice } from '../models/PushDevice.js';
import { CUSTOMER_TOKEN_TTL_SECONDS, type Shopper } from '../middleware/customerSession.js';
import { parseLang } from '../lib/i18n.js';

const PLATFORMS = ['android', 'ios'] as const;
// Old devices beyond this are dropped, so one account cannot pile up tokens.
const MAX_DEVICES_PER_OWNER = 10;

function readDeviceId(value: unknown): string | null {
  return typeof value === 'string' && /^[A-Za-z0-9._:-]{8,200}$/.test(value) ? value : null;
}

/**
 * Saves this device's FCM token for whoever holds the bearer token. Called at
 * launch, after sign-in or sign-out, whenever Firebase rotates the token, and
 * when the user switches the app's language — `lang` (or, without it, the
 * request's Accept-Language) is the language this device's pushes are sent in.
 * Safe to repeat: the device's previous token, owner and language are overwritten.
 */
export async function registerPushToken(req: Request, res: Response) {
  const shopper = req.shopper as Shopper;
  const body = (req.body ?? {}) as { deviceId?: unknown; token?: unknown; platform?: unknown; lang?: unknown };

  const deviceId = readDeviceId(body.deviceId);
  const token = typeof body.token === 'string' ? body.token.trim() : '';
  const platform = PLATFORMS.find((p) => p === body.platform);
  if (!deviceId || !token || token.length > 4096 || !platform) {
    res.status(400).json({ error: 'Send deviceId, token and platform ("android" or "ios").' });
    return;
  }
  const lang = body.lang === undefined ? req.lang : parseLang(body.lang);
  if (!lang) {
    res.status(400).json({ error: 'lang must be "uz", "ru" or "en".' });
    return;
  }

  const now = new Date();
  // A token belongs to one device. If the app was reinstalled under a new
  // device id, the old row would otherwise get the same notifications twice.
  await PushDevice.deleteMany({ token, deviceId: { $ne: deviceId } });
  const fields = { token, platform, lang, ownerKind: shopper.kind, ownerId: shopper.id, updatedAt: now };
  await PushDevice.updateOne(
    { deviceId },
    shopper.kind === 'guest'
      ? { $set: { ...fields, expiresAt: new Date(now.getTime() + CUSTOMER_TOKEN_TTL_SECONDS * 1000) } }
      : { $set: fields, $unset: { expiresAt: 1 } },
    { upsert: true }
  );

  const extra = await PushDevice.find({ ownerKind: shopper.kind, ownerId: shopper.id }, { _id: 1 })
    .sort({ updatedAt: -1 })
    .skip(MAX_DEVICES_PER_OWNER)
    .lean();
  if (extra.length > 0) await PushDevice.deleteMany({ _id: { $in: extra.map((d) => d._id) } });

  res.json({ ok: true });
}

/** Stops notifications to this device, e.g. when the user turns them off in the app. */
export async function unregisterPushToken(req: Request, res: Response) {
  const shopper = req.shopper as Shopper;
  const deviceId = readDeviceId((req.body as { deviceId?: unknown } | undefined)?.deviceId);
  if (!deviceId) {
    res.status(400).json({ error: 'Send the deviceId.' });
    return;
  }
  await PushDevice.deleteOne({ deviceId, ownerKind: shopper.kind, ownerId: shopper.id });
  res.json({ ok: true });
}
