import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';
import { Worker, WORKER_PROJECTION, WORKER_ROLES, hashPassword } from '../models/Worker.js';
import { Order } from '../models/Order.js';
import { MenuItem } from '../models/MenuItem.js';
import { Customer } from '../models/Customer.js';
import { AppCustomer, isProfileComplete, type AppCustomerDoc } from '../models/AppCustomer.js';
import { slugify, uniqueSlug } from '../lib/ids.js';
import { isValidPhone, normalizePhone } from '../lib/phone.js';
import { andFilters, archivedScope, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';
import { oneOf, trimmedText } from '../lib/parse.js';
import { setUnset } from '../lib/update.js';
import { daysBeforeNow } from '../lib/time.js';

const MIN_PASSWORD = 6;

/** The branch bio's limit, as the model stores it. */
export const MAX_BIO = 500;

/** `bio` off a body: undefined when not sent, an error when too long. */
function readBio(v: unknown): { ok: true; value: string | undefined } | { ok: false; error: string } {
  if (v === undefined) return { ok: true, value: undefined };
  if (v !== null && typeof v !== 'string') return { ok: false, error: 'Bio must be text.' };
  const bio = (v ?? '').trim();
  if (bio.length > MAX_BIO) return { ok: false, error: `Bio must be at most ${MAX_BIO} characters.` };
  return { ok: true, value: bio };
}

const COORD_ERROR = 'Latitude must be between -90 and 90, and longitude between -180 and 180.';
const COORD_PAIR_ERROR = 'Give both latitude and longitude, or leave both blank.';

/** One coordinate. `null`/`""`/absent all mean "no location". */
function parseCoord(v: unknown, limit: number): { ok: true; value: number | null } | { ok: false } {
  if (v === null || v === undefined || v === '') return { ok: true, value: null };
  const n = Number(v);
  if (!Number.isFinite(n) || Math.abs(n) > limit) return { ok: false };
  return { ok: true, value: n };
}

/**
 * Reads a lat/lng pair off a request body. A location is stored only as a
 * complete pair, so one coordinate without the other is refused rather than
 * half-saved.
 */
function readLocation(body: Record<string, unknown>): { ok: true; value: { lat: number; lng: number } | null } | { ok: false; error: string } {
  const lat = parseCoord(body.lat, 90);
  const lng = parseCoord(body.lng, 180);
  if (!lat.ok || !lng.ok) return { ok: false, error: COORD_ERROR };
  if ((lat.value === null) !== (lng.value === null)) return { ok: false, error: COORD_PAIR_ERROR };
  return { ok: true, value: lat.value === null ? null : { lat: lat.value, lng: lng.value as number } };
}

/* — branches — */

export async function listBranches(req: Request, res: Response) {
  const filter = andFilters(archivedScope(req.query.scope), searchFilter(req.query.q, ['name', 'address']));
  res.json(await paginate(Branch, filter, readPageQuery(req), { sort: { name: 1, _id: 1 } }));
}

export async function createBranch(req: Request, res: Response) {
  const body = req.body as Record<string, unknown>;
  const name = trimmedText(body.name);
  if (!name) {
    res.status(400).json({ error: 'Branch name is required.' });
    return;
  }

  const location = readLocation(body);
  if (!location.ok) {
    res.status(400).json({ error: location.error });
    return;
  }

  const bio = readBio(body.bio);
  if (!bio.ok) {
    res.status(400).json({ error: bio.error });
    return;
  }

  const id = await uniqueSlug(slugify(name), (candidate) => Branch.exists({ id: candidate }).then(Boolean));
  const branch = await Branch.create({
    bio: bio.value ?? '',
    id,
    name,
    address: trimmedText(body.address),
    phone: trimmedText(body.phone),
    ...(location.value ?? {}),
    opensAt: trimmedText(body.opensAt) || '07:00',
    closesAt: trimmedText(body.closesAt) || '21:00',
    isOpen: body.isOpen !== false,
    active: body.active !== false,
  });
  res.status(201).json(branch);
}

export async function updateBranch(req: Request, res: Response) {
  const body = req.body as Record<string, unknown>;
  const set: Record<string, unknown> = {};
  const unset: Record<string, unknown> = {};

  if (typeof body.name === 'string' && body.name.trim()) set.name = body.name.trim();
  if (typeof body.address === 'string') set.address = body.address.trim();
  if (typeof body.phone === 'string') set.phone = body.phone.trim();
  if (typeof body.opensAt === 'string' && body.opensAt.trim()) set.opensAt = body.opensAt.trim();
  if (typeof body.closesAt === 'string' && body.closesAt.trim()) set.closesAt = body.closesAt.trim();
  if (typeof body.isOpen === 'boolean') set.isOpen = body.isOpen;
  if (typeof body.archived === 'boolean') set.archived = body.archived;
  if (typeof body.active === 'boolean') set.active = body.active;

  const bio = readBio(body.bio);
  if (!bio.ok) {
    res.status(400).json({ error: bio.error });
    return;
  }
  if (bio.value !== undefined) set.bio = bio.value;

  // Only touched when the caller actually sent a coordinate field, so a patch
  // that omits them leaves an existing location alone.
  if ('lat' in body || 'lng' in body) {
    const location = readLocation(body);
    if (!location.ok) {
      res.status(400).json({ error: location.error });
      return;
    }
    if (location.value) {
      set.lat = location.value.lat;
      set.lng = location.value.lng;
    } else {
      unset.lat = '';
      unset.lng = '';
    }
  }

  const branch = await Branch.findOneAndUpdate({ id: req.params.id }, setUnset(set, unset), { new: true, projection: { _id: 0 } }).lean();
  if (!branch) {
    res.status(404).json({ error: 'Branch not found' });
    return;
  }
  res.json(branch);
}

/**
 * Branches are archived, never deleted — their tickets and loyalty history
 * still have to resolve. Staff are deactivated along with it so nobody is left
 * holding a sign-in to a closed shop.
 */
export async function archiveBranch(req: Request, res: Response) {
  const branch = await Branch.findOneAndUpdate(
    { id: req.params.id },
    { archived: true },
    { new: true, projection: { _id: 0 } }
  ).lean();
  if (!branch) {
    res.status(404).json({ error: 'Branch not found' });
    return;
  }
  await Worker.updateMany({ branchId: branch.id }, { active: false });
  res.json(branch);
}

/* — workers — */

export async function listWorkers(req: Request, res: Response) {
  const branchId = trimmedText(req.query.branchId);
  const filter = andFilters(branchId ? { branchId } : null, searchFilter(req.query.q, ['name', 'phone']));
  res.json(await paginate(Worker, filter, readPageQuery(req), { sort: { name: 1, _id: 1 }, projection: WORKER_PROJECTION }));
}

export async function createWorker(req: Request, res: Response) {
  const body = req.body as Record<string, unknown>;
  const name = trimmedText(body.name);
  const phone = normalizePhone(body.phone);
  const password = typeof body.password === 'string' ? body.password : '';
  const branchId = typeof body.branchId === 'string' ? body.branchId : '';

  if (!name) {
    res.status(400).json({ error: 'Worker name is required.' });
    return;
  }
  if (!isValidPhone(phone)) {
    res.status(400).json({ error: 'Enter a valid phone number — it is what they sign in with.' });
    return;
  }
  if (password.length < MIN_PASSWORD) {
    res.status(400).json({ error: `Password must be at least ${MIN_PASSWORD} characters.` });
    return;
  }

  const branch = await Branch.findOne({ id: branchId, archived: { $ne: true } }).lean();
  if (!branch) {
    res.status(400).json({ error: 'Pick an active branch for this worker.' });
    return;
  }
  if (await Worker.exists({ phone })) {
    res.status(400).json({ error: 'Another worker already signs in with that phone number.' });
    return;
  }

  const id = await uniqueSlug(slugify(name) || 'worker', (candidate) => Worker.exists({ id: candidate }).then(Boolean));
  await Worker.create({
    id,
    name,
    phone,
    passwordHash: await hashPassword(password),
    role: oneOf(WORKER_ROLES, body.role) ? body.role : 'barista',
    branchId: branch.id,
    active: body.active !== false,
  });

  const created = await Worker.findOne({ id }, WORKER_PROJECTION).lean();
  res.status(201).json(created);
}

/**
 * Also the reassignment route — moving a worker between filials is a change of
 * `branchId`, which takes effect the next time they sign in.
 */
export async function updateWorker(req: Request, res: Response) {
  const body = req.body as Record<string, unknown>;
  const update: Record<string, unknown> = {};

  if (typeof body.name === 'string' && body.name.trim()) update.name = body.name.trim();
  if (typeof body.active === 'boolean') update.active = body.active;

  if (oneOf(WORKER_ROLES, body.role)) update.role = body.role;

  if (body.phone !== undefined) {
    const phone = normalizePhone(body.phone);
    if (!isValidPhone(phone)) {
      res.status(400).json({ error: 'Enter a valid phone number.' });
      return;
    }
    if (await Worker.exists({ phone, id: { $ne: req.params.id } })) {
      res.status(400).json({ error: 'Another worker already signs in with that phone number.' });
      return;
    }
    update.phone = phone;
  }

  if (typeof body.branchId === 'string' && body.branchId) {
    const branch = await Branch.findOne({ id: body.branchId, archived: { $ne: true } }).lean();
    if (!branch) {
      res.status(400).json({ error: 'That branch does not exist or is archived.' });
      return;
    }
    update.branchId = branch.id;
  }

  if (body.password !== undefined) {
    const password = typeof body.password === 'string' ? body.password : '';
    if (password.length < MIN_PASSWORD) {
      res.status(400).json({ error: `Password must be at least ${MIN_PASSWORD} characters.` });
      return;
    }
    update.passwordHash = await hashPassword(password);
  }

  const worker = await Worker.findOneAndUpdate({ id: req.params.id }, update, { new: true, projection: WORKER_PROJECTION }).lean();
  if (!worker) {
    res.status(404).json({ error: 'Worker not found' });
    return;
  }
  res.json(worker);
}

export async function deleteWorker(req: Request, res: Response) {
  const worker = await Worker.findOneAndDelete({ id: req.params.id }).lean();
  if (!worker) {
    res.status(404).json({ error: 'Worker not found' });
    return;
  }
  res.json({ ok: true });
}

/* — overview — */

/**
 * One row per branch for the owner's dashboard. Revenue counts completed
 * tickets only, matching the per-branch Analytics screen.
 */
export async function ownerOverview(_req: Request, res: Response) {
  const branches = await Branch.find({ archived: { $ne: true } }, { _id: 0 }).sort({ name: 1 }).lean();
  const since = daysBeforeNow(30);

  const [revenueRows, openRows, workerRows, menuCount, customerRows] = await Promise.all([
    Order.aggregate<{ _id: string; revenue: number; orders: number }>([
      { $match: { status: 'completed', completedAt: { $gte: since } } },
      { $group: { _id: '$branchId', revenue: { $sum: '$total' }, orders: { $sum: 1 } } },
    ]),
    Order.aggregate<{ _id: string; open: number }>([
      { $match: { status: { $in: ['pending', 'new', 'ready'] } } },
      { $group: { _id: '$branchId', open: { $sum: 1 } } },
    ]),
    Worker.aggregate<{ _id: string; count: number }>([
      { $match: { active: true } },
      { $group: { _id: '$branchId', count: { $sum: 1 } } },
    ]),
    // The menu is chain-wide, so this is one number every branch shares —
    // grouping it by branch would come back empty.
    MenuItem.countDocuments({ archived: { $ne: true } }),
    Customer.aggregate<{ _id: string; count: number }>([{ $group: { _id: '$branchId', count: { $sum: 1 } } }]),
  ]);

  const index = <T extends { _id: string }>(rows: T[]) => new Map(rows.map((r) => [r._id, r]));
  const revenue = index(revenueRows);
  const open = index(openRows);
  const workers = index(workerRows);
  const customers = index(customerRows);

  const rows = branches.map((b) => ({
    branch: b,
    revenue30d: revenue.get(b.id)?.revenue ?? 0,
    orders30d: revenue.get(b.id)?.orders ?? 0,
    openTickets: open.get(b.id)?.open ?? 0,
    workers: workers.get(b.id)?.count ?? 0,
    menuItems: menuCount,
    customers: customers.get(b.id)?.count ?? 0,
  }));

  res.json({
    days: 30,
    branches: rows,
    totals: {
      branches: rows.length,
      revenue30d: rows.reduce((a, r) => a + r.revenue30d, 0),
      orders30d: rows.reduce((a, r) => a + r.orders30d, 0),
      openTickets: rows.reduce((a, r) => a + r.openTickets, 0),
      workers: rows.reduce((a, r) => a + r.workers, 0),
    },
  });
}

/**
 * Everyone signed up in the mobile app, newest first. `?q` is a name, or part of
 * a phone number when it has no letters ("+998 90 12" finds 9989012…). Each row carries
 * how many tickets the person placed from the app and when they last did.
 */
export async function listAppUsers(req: Request, res: Response) {
  const q = typeof req.query.q === 'string' ? req.query.q.trim() : '';
  // Letters mean a name; otherwise it is (part of) a number, spaces and "+" aside.
  const digits = /\p{L}/u.test(q) ? '' : q.replace(/\D/g, '');
  const filter = digits ? { phone: { $regex: digits } } : (searchFilter(q, ['fullName']) ?? {});
  const page = await paginate<AppCustomerDoc>(AppCustomer, filter, readPageQuery(req), {
    sort: { createdAt: -1, _id: -1 },
    projection: { _id: 0, id: 1, phone: 1, fullName: 1, birthDate: 1, createdAt: 1 },
  });

  const ids = page.docs.map((d) => d.id);
  const stats = await Order.aggregate<{ _id: string; orders: number; lastOrderAt: Date }>([
    { $match: { appCustomerId: { $in: ids } } },
    { $group: { _id: '$appCustomerId', orders: { $sum: 1 }, lastOrderAt: { $max: '$placedAt' } } },
  ]);
  const byId = new Map(stats.map((s) => [s._id, s]));

  res.json({
    ...page,
    docs: page.docs.map((d) => ({
      id: d.id,
      phone: d.phone,
      fullName: d.fullName,
      birthDate: d.birthDate || null,
      profileComplete: isProfileComplete(d),
      createdAt: d.createdAt,
      orders: byId.get(d.id)?.orders ?? 0,
      lastOrderAt: byId.get(d.id)?.lastOrderAt ?? null,
    })),
  });
}
