import type { Request, Response } from 'express';
import { AppCustomer, GENDERS, type AppCustomerDoc } from '../models/AppCustomer.js';
import { Branch } from '../models/Branch.js';
import { Cart } from '../models/Cart.js';

/** What the app is allowed to see of an account — no token version, no internals. */
export function profileView(c: AppCustomerDoc) {
  return {
    id: c.id,
    phone: c.phone,
    fullName: c.fullName,
    birthDate: c.birthDate || null,
    gender: c.gender || null,
    email: c.email || null,
    preferredBranchId: c.preferredBranchId || null,
    profileComplete: Boolean(c.fullName),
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

/** Blank, `null` and absent all mean "not given". */
function optionalString(v: unknown): string | null {
  if (v === undefined || v === null) return '';
  return typeof v === 'string' ? v.trim() : null;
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
 * The profile screen shown right after the first verification. It is a full
 * replacement of these fields: `fullName` is required and any optional field
 * left out is cleared. The phone number is not editable here.
 */
export async function updateProfile(req: Request, res: Response) {
  const body = (req.body ?? {}) as Record<string, unknown>;

  const fullName = typeof body.fullName === 'string' ? body.fullName.trim().replace(/\s+/g, ' ') : '';
  if (fullName.length < 2 || fullName.length > 80) {
    res.status(400).json({ error: 'Full name must be between 2 and 80 characters.' });
    return;
  }

  const birthDate = optionalString(body.birthDate);
  if (birthDate === null || (birthDate !== '' && !isRealDate(birthDate))) {
    res.status(400).json({ error: 'Birth date must be a past date written as YYYY-MM-DD.' });
    return;
  }

  const gender = optionalString(body.gender);
  if (gender === null || (gender !== '' && !(GENDERS as readonly string[]).includes(gender))) {
    res.status(400).json({ error: `Gender must be one of ${GENDERS.join(', ')}.` });
    return;
  }

  const email = optionalString(body.email);
  if (email === null || (email !== '' && (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)))) {
    res.status(400).json({ error: 'Enter a valid email address.' });
    return;
  }

  const preferredBranchId = optionalString(body.preferredBranchId);
  if (preferredBranchId === null) {
    res.status(400).json({ error: 'Preferred branch must be a branch id.' });
    return;
  }
  if (preferredBranchId !== '' && !(await Branch.exists({ id: preferredBranchId, archived: { $ne: true } }))) {
    res.status(400).json({ error: 'That branch does not exist.' });
    return;
  }

  const updated = await AppCustomer.findOneAndUpdate(
    { id: (req.appCustomer as AppCustomerDoc).id },
    { $set: { fullName, birthDate, gender, email, preferredBranchId } },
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
  const { id } = req.appCustomer as AppCustomerDoc;
  await Promise.all([AppCustomer.deleteOne({ id }), Cart.deleteOne({ customerId: id })]);
  res.json({ ok: true });
}
