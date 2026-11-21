import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';

/**
 * Which branches the customer app may see and order from: not archived and
 * not switched inactive by the owner. A branch saved before `active` existed
 * has no such field and counts as active. See docs/menu-active-and-branches.md.
 */
export const APP_VISIBLE_BRANCH = { archived: { $ne: true }, active: { $ne: false } } as const;

/** `?branchId=`: a visible branch's id, `null` when absent, `undefined` when it names no visible branch. */
export async function readBranchParam(req: Request): Promise<string | null | undefined> {
  const id = req.query.branchId;
  if (typeof id !== 'string' || !id) return null;
  return (await Branch.exists({ id, ...APP_VISIBLE_BRANCH })) ? id : undefined;
}

/** The answer for a `?branchId=` that names no visible branch. */
export function refuseBranch(res: Response): void {
  res.status(404).json({ error: 'Branch not found', code: 'BRANCH_NOT_FOUND' });
}
