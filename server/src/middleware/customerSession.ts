import { randomUUID } from 'crypto';
import type { NextFunction, Request, Response } from 'express';
import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { AppCustomer, isProfileComplete, type AppCustomerDoc } from '../models/AppCustomer.js';

/** Who is shopping: a signed-in app account, or a guest with no account. */
export interface Shopper {
  kind: 'customer' | 'guest';
  /** The account id for a customer, the guest id for a guest. */
  id: string;
}

declare global {
  // eslint-disable-next-line @typescript-eslint/no-namespace
  namespace Express {
    interface Request {
      /** Set by requireShopper / requireCustomer. */
      shopper?: Shopper;
      /** Set alongside `shopper` when it is a signed-in customer. */
      appCustomer?: AppCustomerDoc;
    }
  }
}

/**
 * Sign-in for the customer mobile app, and nothing else. Owner and staff
 * sessions live in ./session.ts on their own cookies; this file shares no code
 * with them. The two are kept apart on purpose: the app carries
 * `Authorization: Bearer <token>` with `role: 'customer'` or `'guest'`, while
 * owner/staff read cookies and check their own role, so a token from one
 * surface is refused by every route of the other.
 */
const TOKEN_TTL = '30d';
export const CUSTOMER_TOKEN_TTL_SECONDS = 30 * 24 * 60 * 60;

export function signCustomerToken(customer: { id: string; tokenVersion: number }): string {
  return jwt.sign({ role: 'customer', customerId: customer.id, v: customer.tokenVersion }, env.jwtSecret, { expiresIn: TOKEN_TTL });
}

/**
 * A guest has no account and no database row — the token *is* the identity.
 * That makes it stateless (it cannot be revoked, only expire), which is fine
 * for something that can browse, keep a cart and place tickets but holds no
 * personal data.
 */
export function newGuestId(): string {
  return randomUUID();
}

export function signGuestToken(guestId: string): string {
  return jwt.sign({ role: 'guest', guestId }, env.jwtSecret, { expiresIn: TOKEN_TTL });
}

function readBearer(req: Request): jwt.JwtPayload | null {
  const match = /^Bearer\s+(.+)$/i.exec(req.header('authorization') ?? '');
  if (!match) return null;
  try {
    return jwt.verify(match[1], env.jwtSecret) as jwt.JwtPayload;
  } catch {
    return null;
  }
}

/** The guest id in a valid guest token, or null. Used to carry a guest's cart into a new account. */
export function readGuestId(req: Request): string | null {
  const p = readBearer(req);
  return p && p.role === 'guest' && typeof p.guestId === 'string' ? p.guestId : null;
}

function unauthenticated(res: Response) {
  res.status(401).json({ error: 'Not authenticated' });
}

/** The owner froze this account (see appUsers.controller). */
export function accountFrozen(res: Response) {
  res.status(403).json({ error: 'This account is frozen. Contact Robusta to restore it.', code: 'ACCOUNT_FROZEN' });
}

/**
 * Accepts a guest token or a customer token. A customer token must belong to an
 * account that still exists and whose version has not been revoked by a logout —
 * the account is loaded on every request, so a deleted account stops working at
 * once rather than at token expiry.
 */
export async function requireShopper(req: Request, res: Response, next: NextFunction) {
  try {
    const p = readBearer(req);
    if (!p) return unauthenticated(res);

    if (p.role === 'guest' && typeof p.guestId === 'string') {
      req.shopper = { kind: 'guest', id: p.guestId };
      return next();
    }

    if (p.role === 'customer' && typeof p.customerId === 'string' && typeof p.v === 'number') {
      const customer = await AppCustomer.findOne({ id: p.customerId }, { _id: 0 }).lean();
      if (!customer || customer.tokenVersion !== p.v) return unauthenticated(res);
      if (customer.frozen) return accountFrozen(res);
      req.appCustomer = customer;
      req.shopper = { kind: 'customer', id: customer.id };
      return next();
    }

    unauthenticated(res);
  } catch (err) {
    next(err);
  }
}

/** For routes that only make sense for a real account — profile, logout, deletion. */
export async function requireCustomer(req: Request, res: Response, next: NextFunction) {
  await requireShopper(req, res, (err?: unknown) => {
    if (err) return next(err);
    if (req.shopper?.kind !== 'customer') {
      res.status(401).json({ error: 'Sign in to use this.', code: 'SIGN_IN_REQUIRED' });
      return;
    }
    next();
  });
}

/**
 * A signed-in customer must finish the profile screen (name and date of birth) before ordering, so
 * their ticket carries a name. Guests give a name at checkout instead.
 */
export function requireProfile(req: Request, res: Response, next: NextFunction) {
  if (req.shopper?.kind === 'customer' && !(req.appCustomer && isProfileComplete(req.appCustomer))) {
    res.status(403).json({ error: 'Complete your profile first.', code: 'PROFILE_INCOMPLETE' });
    return;
  }
  next();
}
