import type { NextFunction, Request, Response } from 'express';
import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { AppCustomer, type AppCustomerDoc } from '../models/AppCustomer.js';

declare global {
  // eslint-disable-next-line @typescript-eslint/no-namespace
  namespace Express {
    interface Request {
      /** Set by requireCustomer — the signed-in mobile-app account. */
      appCustomer?: AppCustomerDoc;
    }
  }
}

/**
 * Sign-in for the customer mobile app, and nothing else. Owner and staff
 * sessions live in ./session.ts on their own cookies; this file shares no code
 * with them. The two are kept apart on purpose: the app carries
 * `Authorization: Bearer <token>` with `role: 'customer'`, while owner/staff
 * read cookies and check their own role, so a token from one surface is
 * refused by every route of the other.
 */
const CUSTOMER_TOKEN_TTL = '30d';
export const CUSTOMER_TOKEN_TTL_SECONDS = 30 * 24 * 60 * 60;

export function signCustomerToken(customer: { id: string; tokenVersion: number }): string {
  return jwt.sign({ role: 'customer', customerId: customer.id, v: customer.tokenVersion }, env.jwtSecret, {
    expiresIn: CUSTOMER_TOKEN_TTL,
  });
}

/**
 * Requires a valid customer token whose account still exists and whose version
 * has not been revoked by a logout. The account is loaded on every request, so
 * a deleted account stops working immediately rather than at token expiry.
 */
export async function requireCustomer(req: Request, res: Response, next: NextFunction) {
  try {
    const match = /^Bearer\s+(.+)$/i.exec(req.header('authorization') ?? '');
    if (!match) {
      res.status(401).json({ error: 'Not authenticated' });
      return;
    }

    let payload: jwt.JwtPayload;
    try {
      payload = jwt.verify(match[1], env.jwtSecret) as jwt.JwtPayload;
    } catch {
      res.status(401).json({ error: 'Not authenticated' });
      return;
    }
    if (payload.role !== 'customer' || typeof payload.customerId !== 'string' || typeof payload.v !== 'number') {
      res.status(401).json({ error: 'Not authenticated' });
      return;
    }

    const customer = await AppCustomer.findOne({ id: payload.customerId }, { _id: 0 }).lean();
    if (!customer || customer.tokenVersion !== payload.v) {
      res.status(401).json({ error: 'Not authenticated' });
      return;
    }
    req.appCustomer = customer;
    next();
  } catch (err) {
    next(err);
  }
}

/** Ordering needs a name on the ticket, so it waits for the profile screen. */
export function requireProfile(req: Request, res: Response, next: NextFunction) {
  if (!req.appCustomer?.fullName) {
    res.status(403).json({ error: 'Complete your profile first.', code: 'PROFILE_INCOMPLETE' });
    return;
  }
  next();
}
