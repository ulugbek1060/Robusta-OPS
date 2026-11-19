import { randomUUID } from 'crypto';
import type { Request, Response } from 'express';
import { AppCustomer, isProfileComplete } from '../models/AppCustomer.js';
import { OtpCode } from '../models/OtpCode.js';
import { Cart } from '../models/Cart.js';
import { Order } from '../models/Order.js';
import { PushDevice } from '../models/PushDevice.js';
import { isValidPhone, normalizePhone } from '../lib/phone.js';
import { getSmsProvider } from '../lib/sms.js';
import { createWindowLimiter } from '../lib/rateLimit.js';
import {
  OTP_MAX_ATTEMPTS,
  OTP_MAX_PER_HOUR,
  OTP_RESEND_SECONDS,
  OTP_TTL_SECONDS,
  generateCode,
  hashCode,
  hashesMatch,
} from '../lib/otp.js';
import { CUSTOMER_TOKEN_TTL_SECONDS, newGuestId, readGuestId, signCustomerToken, signGuestToken } from '../middleware/customerSession.js';
import { profileView } from './appProfile.controller.js';
import { HOUR_MS } from '../lib/time.js';
import { otpSmsText } from '../lib/i18n.js';
import { env } from '../config/env.js';

/** The App Store / Google Play review account, when one is configured. */
function isReviewPhone(phone: string): boolean {
  return !!env.review.phone && !!env.review.code && phone === env.review.phone;
}

// Per client address, on top of the per-phone limits below: one device
// sweeping through many phone numbers is stopped here.
const requestLimiter = createWindowLimiter(20, HOUR_MS);
const verifyLimiter = createWindowLimiter(60, HOUR_MS);
const guestLimiter = createWindowLimiter(30, HOUR_MS);

function tooMany(res: Response, retryAfterSec: number, error: string) {
  res.set('Retry-After', String(retryAfterSec));
  res.status(429).json({ error, retryAfterSec });
}

/**
 * Guest mode: a token with no sign-in at all. With it the app can keep a cart,
 * place tickets and follow them — everything except the profile. It is meant to
 * be requested once, on first launch, and stored. Cheap to ask for, so it is
 * limited per address to stop it being used to mint carts in bulk.
 */
export async function startGuest(req: Request, res: Response) {
  const check = guestLimiter.take(req.ip ?? 'unknown');
  if (!check.ok) {
    tooMany(res, check.retryAfterSec, 'Too many requests. Try again later.');
    return;
  }
  const guestId = newGuestId();
  res.json({ token: signGuestToken(guestId), tokenType: 'Bearer', expiresIn: CUSTOMER_TOKEN_TTL_SECONDS, kind: 'guest', guestId });
}

/**
 * If the app verifies while holding a guest token, the guest's cart and past
 * tickets move into the account, so signing up in the middle of checkout loses
 * nothing. An account that already has a cart keeps it — the guest's is
 * discarded rather than overwriting something the person built elsewhere.
 * This is best-effort: a hiccup here must not fail the sign-in itself.
 */
async function adoptGuest(req: Request, customerId: string) {
  const guestId = readGuestId(req);
  if (!guestId) return;
  try {
    if (await Cart.exists({ customerId })) {
      await Cart.deleteOne({ customerId: guestId });
    } else {
      await Cart.updateOne({ customerId: guestId }, { $set: { customerId }, $unset: { expiresAt: 1 } });
    }
    await Order.updateMany({ guestId }, { $set: { appCustomerId: customerId }, $unset: { guestId: 1 } });
    await PushDevice.updateMany(
      { ownerKind: 'guest', ownerId: guestId },
      { $set: { ownerKind: 'customer', ownerId: customerId }, $unset: { expiresAt: 1 } }
    );
  } catch (err) {
    console.error('[guest] could not carry the guest cart into the account', err);
  }
}

/**
 * Step 1: send a 6-digit code. The answer is the same whether or not the phone
 * already has an account, so this cannot be used to find out who is registered.
 */
export async function requestOtp(req: Request, res: Response) {
  const phone = normalizePhone((req.body as { phone?: unknown })?.phone);
  if (!isValidPhone(phone)) {
    res.status(400).json({ error: 'Enter a valid phone number.' });
    return;
  }

  // The store reviewers' account (env REVIEW_PHONE / REVIEW_CODE): same limits
  // and same verify step, but the code is the fixed one and no SMS goes out, so
  // it works before the SMS gateway does.
  const review = isReviewPhone(phone);
  const sms = review ? null : getSmsProvider();
  if (!review && !sms) {
    res.status(503).json({ error: 'SMS delivery is not configured.' });
    return;
  }

  const ip = req.ip ?? 'unknown';
  const ipCheck = requestLimiter.take(ip);
  if (!ipCheck.ok) {
    tooMany(res, ipCheck.retryAfterSec, 'Too many requests. Try again later.');
    return;
  }

  const now = Date.now();
  const existing = await OtpCode.findOne({ phone }, { sentAt: 1 }).lean();
  const recent = (existing?.sentAt ?? []).map((d) => d.getTime()).filter((t) => now - t < HOUR_MS).sort((a, b) => a - b);

  const last = recent[recent.length - 1];
  if (last !== undefined && now - last < OTP_RESEND_SECONDS * 1000) {
    tooMany(res, Math.ceil((last + OTP_RESEND_SECONDS * 1000 - now) / 1000), 'Please wait before asking for another code.');
    return;
  }
  if (recent.length >= OTP_MAX_PER_HOUR) {
    tooMany(res, Math.ceil((recent[0] + HOUR_MS - now) / 1000), 'Too many codes requested for this number. Try again later.');
    return;
  }

  const code = review ? env.review.code : generateCode();
  await OtpCode.updateOne(
    { phone },
    {
      $set: {
        codeHash: hashCode(phone, code),
        expiresAt: new Date(now + OTP_TTL_SECONDS * 1000),
        attempts: 0,
        sentAt: [...recent, now].map((t) => new Date(t)),
        purgeAt: new Date(now + HOUR_MS),
      },
    },
    { upsert: true }
  );

  try {
    if (sms) await sms.send(phone, otpSmsText(req.lang, code, OTP_TTL_SECONDS / 60));
  } catch (err) {
    // The send stays counted against the limits, so a failing gateway cannot
    // be used to hammer the endpoint.
    console.error('[otp] SMS send failed', err);
    res.status(502).json({ error: 'Could not send the SMS. Try again shortly.' });
    return;
  }

  res.json({
    ok: true,
    expiresInSeconds: OTP_TTL_SECONDS,
    resendAfterSeconds: OTP_RESEND_SECONDS,
    // Testing aid: only the dev console provider sets this, and it is refused in production.
    ...(sms?.exposesCode ? { devCode: code } : {}),
  });
}

/**
 * Step 2: trade the code for a token. First verification of a phone creates the
 * account with an empty profile (`isNewUser: true`); the app then sends the
 * person to the profile screen while `profileComplete` is false.
 */
export async function verifyOtp(req: Request, res: Response) {
  const body = (req.body ?? {}) as { phone?: unknown; code?: unknown };
  const phone = normalizePhone(body.phone);
  const code = typeof body.code === 'string' ? body.code.trim() : '';
  if (!isValidPhone(phone) || !/^\d{6}$/.test(code)) {
    res.status(400).json({ error: 'Enter your phone number and the 6-digit code.' });
    return;
  }

  const ipCheck = verifyLimiter.take(req.ip ?? 'unknown');
  if (!ipCheck.ok) {
    tooMany(res, ipCheck.retryAfterSec, 'Too many attempts. Try again later.');
    return;
  }

  // Spend one of the code's guesses *before* looking at whether it was right.
  // The increment is atomic and conditional on attempts < max, so a burst of
  // parallel guesses still gets at most OTP_MAX_ATTEMPTS looks at the answer.
  const row = await OtpCode.findOneAndUpdate(
    { phone, codeHash: { $ne: null }, expiresAt: { $gt: new Date() }, attempts: { $lt: OTP_MAX_ATTEMPTS } },
    { $inc: { attempts: 1 } },
    { new: true, lean: true }
  );
  if (!row || !row.codeHash) {
    res.status(400).json({ error: 'That code has expired or was used too many times. Request a new one.', code: 'OTP_EXPIRED' });
    return;
  }

  if (!hashesMatch(hashCode(phone, code), row.codeHash)) {
    res.status(400).json({ error: 'Incorrect code.', code: 'OTP_INCORRECT', attemptsLeft: Math.max(0, OTP_MAX_ATTEMPTS - row.attempts) });
    return;
  }

  // Single use. Two requests carrying the right code can both get this far;
  // only the one that flips codeHash to null goes on.
  const consumed = await OtpCode.updateOne({ _id: row._id, codeHash: row.codeHash }, { $set: { codeHash: null } });
  if (consumed.modifiedCount !== 1) {
    res.status(400).json({ error: 'That code has already been used.', code: 'OTP_EXPIRED' });
    return;
  }

  const result = await AppCustomer.findOneAndUpdate(
    { phone },
    { $setOnInsert: { id: randomUUID(), createdAt: new Date() } },
    { upsert: true, new: true, lean: true, includeResultMetadata: true }
  );
  const customer = result.value;
  if (!customer) throw new Error('Could not load the account.');

  await adoptGuest(req, customer.id);

  res.json({
    token: signCustomerToken(customer),
    tokenType: 'Bearer',
    expiresIn: CUSTOMER_TOKEN_TTL_SECONDS,
    isNewUser: !result.lastErrorObject?.updatedExisting,
    profileComplete: isProfileComplete(customer),
    profile: profileView(customer),
  });
}

/**
 * Revokes every token issued so far — this device and any other. Their push
 * registrations go too: those devices are signed out and re-register as guests.
 */
export async function logout(req: Request, res: Response) {
  const { id } = req.appCustomer as { id: string };
  await AppCustomer.updateOne({ id }, { $inc: { tokenVersion: 1 } });
  await PushDevice.deleteMany({ ownerKind: 'customer', ownerId: id });
  res.json({ ok: true });
}
