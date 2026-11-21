import type { Request, Response } from 'express';
import { AppCustomer, isProfileComplete, type AppCustomerDoc } from '../models/AppCustomer.js';
import { Order } from '../models/Order.js';
import { OtpCode } from '../models/OtpCode.js';
import { PushDevice } from '../models/PushDevice.js';
import { Branch } from '../models/Branch.js';
import { isValidPhone, normalizePhone } from '../lib/phone.js';
import { andFilters, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';
import { readProfileFields } from './appProfile.controller.js';
import { actorOf } from './stock.controller.js';

/**
 * The owner's view of the people signed up in the customer mobile app: the
 * list, one person's details, corrections to them, and freezing an account.
 */

const MAX_REASON = 300;
const RECENT_ORDERS = 10;

type AppUserRow = Pick<AppCustomerDoc, 'phone' | 'fullName' | 'birthDate' | 'createdAt' | 'frozen' | 'frozenAt' | 'frozenReason' | 'frozenBy'> & { id: string };

function userView(d: AppUserRow, stats?: { orders: number; lastOrderAt: Date | null }) {
  return {
    id: d.id,
    phone: d.phone,
    fullName: d.fullName,
    birthDate: d.birthDate || null,
    profileComplete: isProfileComplete(d),
    createdAt: d.createdAt,
    frozen: !!d.frozen,
    frozenAt: d.frozen ? (d.frozenAt ?? null) : null,
    frozenReason: d.frozen ? d.frozenReason || '' : '',
    frozenBy: d.frozen ? d.frozenBy || '' : '',
    orders: stats?.orders ?? 0,
    lastOrderAt: stats?.lastOrderAt ?? null,
  };
}

const PROJECTION = { _id: 0, id: 1, phone: 1, fullName: 1, birthDate: 1, createdAt: 1, frozen: 1, frozenAt: 1, frozenReason: 1, frozenBy: 1 };

async function orderStats(ids: string[]) {
  const rows = await Order.aggregate<{ _id: string; orders: number; lastOrderAt: Date }>([
    { $match: { appCustomerId: { $in: ids } } },
    { $group: { _id: '$appCustomerId', orders: { $sum: 1 }, lastOrderAt: { $max: '$placedAt' } } },
  ]);
  return new Map(rows.map((r) => [r._id, r]));
}

async function findUser(req: Request, res: Response): Promise<AppUserRow | null> {
  const user = await AppCustomer.findOne({ id: req.params.id }, PROJECTION).lean<AppUserRow>();
  if (!user) res.status(404).json({ error: 'App user not found.' });
  return user;
}

/**
 * Everyone signed up in the mobile app, newest first. `?q` is a name, or part of
 * a phone number when it has no letters ("+998 90 12" finds 9989012…).
 * `?status=frozen|active` narrows to one kind.
 */
export async function listAppUsers(req: Request, res: Response) {
  const q = typeof req.query.q === 'string' ? req.query.q.trim() : '';
  // Letters mean a name; otherwise it is (part of) a number, spaces and "+" aside.
  const digits = /\p{L}/u.test(q) ? '' : q.replace(/\D/g, '');
  const search = digits ? { phone: { $regex: digits } } : searchFilter(q, ['fullName']);
  const status = req.query.status === 'frozen' ? { frozen: true } : req.query.status === 'active' ? { frozen: { $ne: true } } : null;

  const page = await paginate<AppUserRow>(AppCustomer, andFilters(search, status), readPageQuery(req), {
    sort: { createdAt: -1, _id: -1 },
    projection: PROJECTION,
  });
  const stats = await orderStats(page.docs.map((d) => d.id));
  res.json({ ...page, docs: page.docs.map((d) => userView(d, stats.get(d.id))) });
}

/** One person: their details, their latest app orders, and how many devices get notifications. */
export async function getAppUser(req: Request, res: Response) {
  const user = await findUser(req, res);
  if (!user) return;
  const [stats, recent, devices] = await Promise.all([
    orderStats([user.id]),
    Order.find({ appCustomerId: user.id }, { _id: 0, id: 1, branchId: 1, status: 1, total: 1, placedAt: 1 })
      .sort({ placedAt: -1, _id: -1 })
      .limit(RECENT_ORDERS)
      .lean(),
    PushDevice.countDocuments({ ownerKind: 'customer', ownerId: user.id }),
  ]);
  const branches = await Branch.find({ id: { $in: [...new Set(recent.map((o) => o.branchId))] } }, { _id: 0, id: 1, name: 1 }).lean();
  const branchName = new Map(branches.map((b) => [b.id, b.name]));
  res.json({
    ...userView(user, stats.get(user.id)),
    devices,
    recentOrders: recent.map((o) => ({ ...o, branchName: branchName.get(o.branchId) ?? '' })),
  });
}

/**
 * Corrects a person's name, date of birth or phone number. A new number is
 * what they sign in with from then on; the old one stops working.
 */
export async function updateAppUser(req: Request, res: Response) {
  const user = await findUser(req, res);
  if (!user) return;
  const body = (req.body ?? {}) as Record<string, unknown>;

  const fields = readProfileFields(body);
  if (!fields.ok) {
    res.status(400).json({ error: fields.error });
    return;
  }
  const set: Record<string, unknown> = { fullName: fields.fullName, birthDate: fields.birthDate };

  if (body.phone !== undefined) {
    const phone = normalizePhone(body.phone);
    if (!isValidPhone(phone)) {
      res.status(400).json({ error: 'Enter a valid phone number.' });
      return;
    }
    if (phone !== user.phone) {
      if (await AppCustomer.exists({ phone })) {
        res.status(409).json({ error: 'Another app account already uses that phone number.', code: 'PHONE_TAKEN' });
        return;
      }
      set.phone = phone;
    }
  }

  try {
    await AppCustomer.updateOne({ id: user.id }, { $set: set });
  } catch (err) {
    // Two edits racing for the same number: the unique index has the last word.
    if ((err as { code?: number }).code === 11000) {
      res.status(409).json({ error: 'Another app account already uses that phone number.', code: 'PHONE_TAKEN' });
      return;
    }
    throw err;
  }
  // A code sent to the old number must not sign anyone in.
  if (set.phone) await OtpCode.deleteMany({ phone: user.phone });
  await getAppUser(req, res);
}

/**
 * Freezes an account: every device is signed out at once (the token version
 * moves on), notifications stop, and signing in is refused until unfrozen.
 * Tickets already placed are left to the branches.
 */
export async function freezeAppUser(req: Request, res: Response) {
  const user = await findUser(req, res);
  if (!user) return;
  const reason = typeof req.body?.reason === 'string' ? req.body.reason.trim() : '';
  if (!reason) {
    res.status(400).json({ error: 'Write why the account is being frozen.', code: 'REASON_REQUIRED' });
    return;
  }
  if (reason.length > MAX_REASON) {
    res.status(400).json({ error: `Reason must be at most ${MAX_REASON} characters.` });
    return;
  }
  await AppCustomer.updateOne(
    { id: user.id },
    { $set: { frozen: true, frozenAt: new Date(), frozenReason: reason, frozenBy: actorOf(req).byName }, $inc: { tokenVersion: 1 } }
  );
  await PushDevice.deleteMany({ ownerKind: 'customer', ownerId: user.id });
  await getAppUser(req, res);
}

/** Lets the person sign in again. They were signed out when frozen, so they sign in afresh. */
export async function unfreezeAppUser(req: Request, res: Response) {
  const user = await findUser(req, res);
  if (!user) return;
  await AppCustomer.updateOne({ id: user.id }, { $set: { frozen: false }, $unset: { frozenAt: 1, frozenReason: 1, frozenBy: 1 } });
  await getAppUser(req, res);
}
