import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';

/**
 * The Settings screen inside a branch. This is the same document the owner
 * edits from the branch list — a worker just never sees anyone else's.
 */
export async function getStore(req: Request, res: Response) {
  const branch = await Branch.findOne({ id: req.branchId }, { _id: 0 }).lean();
  if (!branch) {
    res.status(404).json({ error: 'Branch not found' });
    return;
  }
  res.json(branch);
}

export async function updateStore(req: Request, res: Response) {
  const body = req.body as Record<string, unknown>;
  const update: Record<string, unknown> = {};

  if (typeof body.name === 'string' && body.name.trim()) update.name = body.name.trim();
  if (typeof body.address === 'string' && body.address.trim()) update.address = body.address.trim();
  if (typeof body.phone === 'string') update.phone = body.phone.trim();
  if (typeof body.opensAt === 'string' && body.opensAt.trim()) update.opensAt = body.opensAt.trim();
  if (typeof body.closesAt === 'string' && body.closesAt.trim()) update.closesAt = body.closesAt.trim();
  if (typeof body.isOpen === 'boolean') update.isOpen = body.isOpen;

  const branch = await Branch.findOneAndUpdate({ id: req.branchId }, update, { new: true, projection: { _id: 0 } }).lean();
  if (!branch) {
    res.status(404).json({ error: 'Branch not found' });
    return;
  }
  res.json(branch);
}
