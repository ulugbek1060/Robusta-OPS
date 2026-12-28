import type { Request, Response } from 'express';
import { env } from '../config/env.js';
import { Branch } from '../models/Branch.js';
import { Worker, verifyPassword } from '../models/Worker.js';
import { normalizePhone, phoneForms } from '../lib/phone.js';
import {
  clearOwnerSession,
  clearStaffSession,
  issueOwnerSession,
  issueStaffSession,
  type StaffSession,
} from '../middleware/session.js';

/* — owner — */

/**
 * The owner signs in with OWNER_PHONE and OWNER_PASSWORD. No branch. A wrong
 * phone and a wrong password return the same message.
 */
export function ownerLogin(req: Request, res: Response) {
  const body = req.body as { phone?: string; password?: string };
  const phone = normalizePhone(body.phone);
  if (!phone || !body.password || !phoneForms(phone).includes(env.ownerPhone) || body.password !== env.ownerPassword) {
    res.status(401).json({ error: 'Phone number or password is incorrect.' });
    return;
  }
  const session = { role: 'owner' as const, name: 'Owner' };
  issueOwnerSession(res, session);
  res.json(session);
}

export function ownerLogout(_req: Request, res: Response) {
  clearOwnerSession(res);
  res.json({ ok: true });
}

export function ownerMe(req: Request, res: Response) {
  res.json(req.owner);
}

/* — staff — */

async function staffBody(session: StaffSession) {
  const branch = await Branch.findOne({ id: session.branchId }, { _id: 0 }).lean();
  return { ...session, branch };
}

/**
 * Staff sign-in from the landing page: a phone number and a password open that
 * worker's own branch, and only theirs.
 *
 * A wrong number and a wrong password return the same message — telling them
 * apart would turn this form into a way to enumerate who works here.
 */
export async function staffLogin(req: Request, res: Response) {
  const body = req.body as { phone?: string; password?: string };
  const phone = normalizePhone(body.phone);
  const password = typeof body.password === 'string' ? body.password : '';

  const failed = () => res.status(401).json({ error: 'Phone number or password is incorrect.' });

  if (!phone || !password) {
    failed();
    return;
  }

  // The number as sent first, then the same one saved without its country code.
  const [sent, other] = phoneForms(phone);
  const worker = (await Worker.findOne({ phone: sent }).lean()) ?? (other ? await Worker.findOne({ phone: other }).lean() : null);
  if (!worker || !worker.active || !(await verifyPassword(password, worker.passwordHash))) {
    failed();
    return;
  }

  const branch = await Branch.findOne({ id: worker.branchId }).lean();
  if (!branch || branch.archived) {
    res.status(403).json({ error: 'Your branch is not active. Ask the owner to reassign you.' });
    return;
  }

  const session: StaffSession = { role: 'worker', name: worker.name, workerId: worker.id, branchId: worker.branchId };
  issueStaffSession(res, session);
  res.json(await staffBody(session));
}

export function staffLogout(_req: Request, res: Response) {
  clearStaffSession(res);
  res.json({ ok: true });
}

export async function staffMe(req: Request, res: Response) {
  res.json(await staffBody(req.staff as StaffSession));
}
