import type { Request, Response } from 'express';
import { PointsMove, POINTS_REASONS } from '../models/PointsMove.js';
import { LoyaltySettings } from '../models/LoyaltySettings.js';
import { andFilters, paginate, readPageQuery } from '../lib/pagination.js';
import { oneOf, queryDate } from '../lib/parse.js';
import { DAY_MS } from '../lib/time.js';
import { DEFAULT_RULES, EARN_PER_MAX, EARN_PER_MIN, loadRules, pointsMismatches } from '../lib/points.js';

/** The chain's loyalty rules (docs/loyalty-points.md), with the defaults and limits for the form. */
async function settingsBody() {
  return { ...(await loadRules()), defaults: DEFAULT_RULES, limits: { earnPer: { min: EARN_PER_MIN, max: EARN_PER_MAX } } };
}

export async function getLoyaltySettings(_req: Request, res: Response) {
  res.json(await settingsBody());
}

/** Owner only. Applies to tickets completed from now on; earlier ones keep the rule they earned under. */
export async function updateLoyaltySettings(req: Request, res: Response) {
  const body = req.body as { enabled?: unknown; earnPer?: unknown };
  const update: Record<string, unknown> = {};
  if (body.enabled !== undefined) {
    if (typeof body.enabled !== 'boolean') {
      res.status(400).json({ error: 'Invalid loyalty settings.', code: 'LOYALTY_INVALID' });
      return;
    }
    update.enabled = body.enabled;
  }
  if (body.earnPer !== undefined) {
    const n = Number(body.earnPer);
    if (!Number.isInteger(n) || n < EARN_PER_MIN || n > EARN_PER_MAX) {
      res.status(400).json({ error: `Sum per point must be a whole number from ${EARN_PER_MIN} to ${EARN_PER_MAX}.`, code: 'EARN_PER_INVALID' });
      return;
    }
    update.earnPer = n;
  }
  await LoyaltySettings.updateOne(
    { _id: 'chain' },
    { $set: { ...update, updatedAt: new Date(), updatedBy: req.owner?.name ?? 'Owner' } },
    { upsert: true, setDefaultsOnInsert: true }
  );
  res.json(await settingsBody());
}

/**
 * Points history, newest first: one branch's (a worker's own, or `?branchId=`
 * for the owner), optionally one customer's, by reason and dates. `format=csv`
 * downloads it.
 */
export async function listPointsMoves(req: Request, res: Response) {
  const branchId = req.branchId ?? (typeof req.query.branchId === 'string' && req.query.branchId ? req.query.branchId : null);
  const from = queryDate(req.query.from);
  const to = queryDate(req.query.to);
  const at: Record<string, Date> = {};
  if (from) at.$gte = from;
  if (to) at.$lte = new Date(to.getTime() + DAY_MS - 1);
  const filter = andFilters(
    branchId ? { branchId } : null,
    typeof req.query.customerId === 'string' && req.query.customerId ? { customerId: req.query.customerId } : null,
    oneOf(POINTS_REASONS, req.query.reason) ? { reason: req.query.reason } : null,
    from || to ? { at } : null
  );

  if (req.query.format === 'csv') {
    const moves = await PointsMove.find(filter, { _id: 0 }).sort({ at: -1, _id: -1 }).limit(10_000).lean();
    const cell = (v: unknown) => `"${String(v ?? '').replace(/"/g, '""')}"`;
    const head = ['at', 'branchId', 'customerId', 'customer', 'reason', 'delta', 'balanceAfter', 'orderId', 'earnPer', 'by', 'note'];
    const body = moves.map((m) =>
      [m.at.toISOString(), m.branchId, m.customerId, m.customerName, m.reason, m.delta, m.balanceAfter, m.orderId, m.rule?.earnPer, m.byName, m.note].map(cell).join(',')
    );
    res.set('Content-Type', 'text/csv; charset=utf-8');
    res.set('Content-Disposition', 'attachment; filename="points-history.csv"');
    res.send(`﻿${[head.join(','), ...body].join('\n')}`);
    return;
  }

  res.json(await paginate(PointsMove, filter, readPageQuery(req), { sort: { at: -1, _id: -1 } }));
}

/** Owner only: customers whose history and balance disagree (docs/loyalty-points.md, "Bir vaqtda yozish"). */
export async function listPointsMismatches(req: Request, res: Response) {
  const branchId = typeof req.query.branchId === 'string' && req.query.branchId ? req.query.branchId : undefined;
  res.json({ docs: await pointsMismatches(branchId) });
}
