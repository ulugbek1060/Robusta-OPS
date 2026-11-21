import type { Request, Response } from 'express';
import { PRODUCT_CATEGORIES } from '../models/Product.js';
import { oneOf } from '../lib/parse.js';
import { requireCosts } from '../lib/costs.js';
import { GROUP_BY, readRange, stats, turnover, turnoverCsv, type Scope } from '../lib/shopReports.js';

/**
 * The shop's turnover and statistics (docs/shop-cost-and-reports.md). The
 * owner sees every branch or picks one with `?branchId`; in the branch panel
 * it is that branch, for managers (and the owner inspecting it) only.
 */
function scopeOf(req: Request): Scope {
  const q = req.query;
  return {
    branchId: req.branchId ?? (typeof q.branchId === 'string' && q.branchId ? q.branchId : null),
    productId: typeof q.productId === 'string' && q.productId ? q.productId : null,
    category: oneOf(PRODUCT_CATEGORIES, q.category) ? q.category : null,
  };
}

/** `GET …/shop/turnover?from=&to=&branchId=&productId=&category=&groupBy=&format=csv` */
export async function getTurnover(req: Request, res: Response) {
  if (!(await requireCosts(req, res))) return;
  const range = readRange(req.query);
  if ('error' in range) {
    res.status(400).json({ error: range.error, code: 'INVALID_RANGE' });
    return;
  }
  const groupBy = oneOf(GROUP_BY, req.query.groupBy) ? req.query.groupBy : 'variant';
  const report = await turnover(range, scopeOf(req), groupBy);
  if (req.query.format === 'csv') {
    res.set('Content-Type', 'text/csv; charset=utf-8');
    res.set('Content-Disposition', `attachment; filename="turnover-${report.from}-${report.to}.csv"`);
    res.send(turnoverCsv(report));
    return;
  }
  res.json(report);
}

/** `GET …/shop/stats?from=&to=&branchId=&category=` — KPIs (with the previous period), series and lists. */
export async function getStats(req: Request, res: Response) {
  if (!(await requireCosts(req, res))) return;
  const range = readRange(req.query);
  if ('error' in range) {
    res.status(400).json({ error: range.error, code: 'INVALID_RANGE' });
    return;
  }
  res.json(await stats(range, scopeOf(req)));
}
