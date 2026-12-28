import type { Request, Response } from 'express';
import { AppCustomer, isProfileComplete, type AppCustomerDoc } from '../models/AppCustomer.js';
import { Cart } from '../models/Cart.js';
import { PushDevice } from '../models/PushDevice.js';
import { OtpCode } from '../models/OtpCode.js';

/** What the app is allowed to see of an account — no token version, no internals. */
export function profileView(c: AppCustomerDoc) {
  return {
    id: c.id,
    phone: c.phone,
    fullName: c.fullName,
    birthDate: c.birthDate || null,
    profileComplete: isProfileComplete(c),
    createdAt: c.createdAt,
  };
}

/**
 * "Who am I?" for either kind of token, so the app can tell a guest from a
 * signed-in customer (and from an expired token, which is a 401) without
 * guessing from a failed call.
 */
export async function getSession(req: Request, res: Response) {
  if (req.appCustomer) {
    res.json({ kind: 'customer', profile: profileView(req.appCustomer) });
    return;
  }
  res.json({ kind: 'guest' });
}

export async function getMe(req: Request, res: Response) {
  res.json(profileView(req.appCustomer as AppCustomerDoc));
}

function isRealDate(value: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const d = new Date(`${value}T00:00:00Z`);
  // The round trip rejects overflow such as 2001-02-30, which Date would
  // otherwise quietly roll into March.
  if (Number.isNaN(d.getTime()) || d.toISOString().slice(0, 10) !== value) return false;
  return d.getUTCFullYear() >= 1900 && d.getTime() <= Date.now();
}

/**
 * The profile screen shown right after the first verification: the name and
 * date of birth, which is optional (empty clears it). The phone number is not editable here.
 */
/** Name and date of birth off a body, checked the same way for the app and the owner. */
export function readProfileFields(body: Record<string, unknown>): { ok: true; fullName: string; birthDate: string } | { ok: false; error: string } {
  const fullName = typeof body.fullName === 'string' ? body.fullName.trim().replace(/\s+/g, ' ') : '';
  if (fullName.length < 2 || fullName.length > 80) return { ok: false, error: 'Full name must be between 2 and 80 characters.' };
  const birthDate = typeof body.birthDate === 'string' ? body.birthDate.trim() : '';
  if (birthDate && !isRealDate(birthDate)) return { ok: false, error: 'Birth date must be a past date written as YYYY-MM-DD.' };
  return { ok: true, fullName, birthDate };
}

export async function updateProfile(req: Request, res: Response) {
  const fields = readProfileFields((req.body ?? {}) as Record<string, unknown>);
  if (!fields.ok) {
    res.status(400).json({ error: fields.error });
    return;
  }
  const { fullName, birthDate } = fields;

  const updated = await AppCustomer.findOneAndUpdate(
    { id: (req.appCustomer as AppCustomerDoc).id },
    // The $unset clears fields older versions of the profile screen collected.
    { $set: { fullName, birthDate }, $unset: { gender: 1, email: 1, preferredBranchId: 1 } },
    { new: true, lean: true, projection: { _id: 0 } }
  );
  if (!updated) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }
  res.json(profileView(updated));
}

/**
 * Account deletion, required by the app stores. The account and its cart are
 * removed and the token stops working at once. Tickets already
 * placed stay: the branch keeps them (name and phone as they were written on
 * the ticket) as its own sales record.
 */
export async function deleteMe(req: Request, res: Response) {
  const { id, phone } = req.appCustomer as AppCustomerDoc;
  await deleteAccount(id, phone);
  res.json({ ok: true });
}

/** Everything an account owns, removed. Shared by the app, the website and the owner panel. */
export async function deleteAccount(id: string, phone: string) {
  await Promise.all([
    AppCustomer.deleteOne({ id }),
    Cart.deleteOne({ customerId: id }),
    PushDevice.deleteMany({ ownerKind: 'customer', ownerId: id }),
    OtpCode.deleteMany({ phone }),
  ]);
}
