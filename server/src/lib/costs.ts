import type { Request, Response } from 'express';
import { Worker } from '../models/Worker.js';

/**
 * Who may see what goods cost (docs/shop-cost-and-reports.md): the owner, and
 * a branch's managers. Baristas still type a receipt's price in, but never see
 * costs, margins or stock value. The role is read from the worker record, not
 * the session, so a change by the owner applies at once.
 */
export async function canSeeCosts(req: Request): Promise<boolean> {
  if (req.staff) {
    const worker = await Worker.findOne({ id: req.staff.workerId, active: true }, { _id: 0, role: 1 }).lean();
    return worker?.role === 'manager';
  }
  return !!req.owner;
}

/** Answers 403 and returns false for anyone who may not see costs. */
export async function requireCosts(req: Request, res: Response): Promise<boolean> {
  if (await canSeeCosts(req)) return true;
  res.status(403).json({ error: 'Only the owner and managers can see costs and reports.', code: 'COSTS_FORBIDDEN' });
  return false;
}

/** The object without its cost fields, for someone who may not see them. */
export function withoutCosts<T extends Record<string, unknown>>(row: T): T {
  const { avgCost: _a, unitCost: _u, costTotal: _c, defaultCost: _d, stockValue: _s, ...rest } = row;
  return rest as T;
}

/** A price typed into a form: a whole sum above zero, `null` when left empty, `undefined` when invalid. */
export function readCost(v: unknown): number | null | undefined {
  if (v === null || v === undefined || v === '') return null;
  const n = Number(v);
  return Number.isFinite(n) && n > 0 && n < 1e10 ? Math.round(n) : undefined;
}
