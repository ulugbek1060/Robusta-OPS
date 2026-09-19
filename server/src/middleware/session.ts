import type { NextFunction, Request, Response } from 'express';
import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';

/**
 * Owner and staff hold *separate* cookies, so one browser can be signed in as
 * both at once — the owner panel and a branch panel in two tabs, each with its
 * own session that the other cannot widen or clobber.
 */
export const OWNER_COOKIE = 'robusta_owner';
export const STAFF_COOKIE = 'robusta_staff';

const MAX_AGE_MS = 7 * 24 * 60 * 60 * 1000;

export interface OwnerSession {
  role: 'owner';
  name: string;
}

export interface StaffSession {
  role: 'worker';
  name: string;
  workerId: string;
  /** The single branch this worker may touch. */
  branchId: string;
}

export type Session = OwnerSession | StaffSession;

declare global {
  // eslint-disable-next-line @typescript-eslint/no-namespace
  namespace Express {
    interface Request {
      owner?: OwnerSession;
      staff?: StaffSession;
      /** Set by requireBranch — the branch this request reads and writes. */
      branchId?: string;
    }
  }
}

const cookieOptions = { httpOnly: true, sameSite: 'lax' as const, maxAge: MAX_AGE_MS };

function sign(payload: Session): string {
  return jwt.sign(payload, env.jwtSecret, { expiresIn: '7d' });
}

export function issueOwnerSession(res: Response, session: OwnerSession): void {
  res.cookie(OWNER_COOKIE, sign(session), cookieOptions);
}

export function issueStaffSession(res: Response, session: StaffSession): void {
  res.cookie(STAFF_COOKIE, sign(session), cookieOptions);
}

export function clearOwnerSession(res: Response): void {
  res.clearCookie(OWNER_COOKIE);
}

export function clearStaffSession(res: Response): void {
  res.clearCookie(STAFF_COOKIE);
}

function decode(req: Request, cookie: string): (jwt.JwtPayload & Partial<Session>) | null {
  const token = req.cookies?.[cookie];
  if (!token) return null;
  try {
    return jwt.verify(token, env.jwtSecret) as jwt.JwtPayload & Partial<Session>;
  } catch {
    return null;
  }
}

/** The role is checked as well as the signature — a staff token in the owner cookie is refused. */
export function readOwner(req: Request): OwnerSession | null {
  const p = decode(req, OWNER_COOKIE);
  if (!p || p.role !== 'owner' || typeof p.name !== 'string') return null;
  return { role: 'owner', name: p.name };
}

export function readStaff(req: Request): StaffSession | null {
  const p = decode(req, STAFF_COOKIE);
  if (!p || p.role !== 'worker') return null;
  if (typeof p.name !== 'string' || typeof p.workerId !== 'string' || typeof p.branchId !== 'string') return null;
  return { role: 'worker', name: p.name, workerId: p.workerId, branchId: p.branchId };
}

export function requireOwner(req: Request, res: Response, next: NextFunction) {
  const owner = readOwner(req);
  if (!owner) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }
  req.owner = owner;
  next();
}

export function requireStaff(req: Request, res: Response, next: NextFunction) {
  const staff = readStaff(req);
  if (!staff) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }
  req.staff = staff;
  next();
}

/**
 * Resolves which branch a request acts on.
 *
 * A worker's branch comes from their signed cookie and nowhere else, so asking
 * for another filial by query or header cannot widen their access. The owner
 * belongs to no branch and must name the one they are inspecting.
 */
export function requireBranch(req: Request, res: Response, next: NextFunction) {
  const staff = readStaff(req);
  if (staff) {
    req.staff = staff;
    req.branchId = staff.branchId;
    next();
    return;
  }

  const owner = readOwner(req);
  if (!owner) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }
  req.owner = owner;

  const asked = typeof req.query.branchId === 'string' ? req.query.branchId : req.header('x-branch-id');
  if (!asked) {
    res.status(400).json({ error: 'Choose a branch first.' });
    return;
  }
  req.branchId = asked;
  next();
}

/** The branch filter every scoped query is built on. */
export function branchFilter(req: Request): { branchId: string } {
  return { branchId: req.branchId as string };
}
