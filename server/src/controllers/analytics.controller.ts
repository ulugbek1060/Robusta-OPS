import type { Request, Response } from 'express';
import { Order } from '../models/Order.js';

function parseRange(req: Request): { from: Date; days: number } {
  const days = Number(req.query.days) || 30;
  const from = new Date(Date.now() - days * 24 * 60 * 60 * 1000);
  return { from, days };
}

/**
 * Revenue is only real once a ticket is handed over — a cancelled or still-open
 * ticket has not become money yet, so only `completed` tickets count here.
 *
 * Everything is scoped to the one branch in the session; the owner's
 * cross-branch figures come from /api/owner/overview instead.
 */
export async function analyticsSummary(req: Request, res: Response) {
  const { from, days } = parseRange(req);
  const branchId = req.branchId as string;

  const completed = await Order.find({ branchId, status: 'completed', completedAt: { $gte: from } }, { _id: 0 }).lean();

  let revenue = 0;
  let unitsSold = 0;
  const perItem: Record<string, { name: string; units: number; revenue: number }> = {};
  const perChannel: Record<string, { orders: number; revenue: number }> = { app: { orders: 0, revenue: 0 }, kiosk: { orders: 0, revenue: 0 }, counter: { orders: 0, revenue: 0 } };

  for (const o of completed) {
    revenue += o.total;
    perChannel[o.channel] = perChannel[o.channel] || { orders: 0, revenue: 0 };
    perChannel[o.channel].orders += 1;
    perChannel[o.channel].revenue += o.total;
    for (const l of o.lines) {
      unitsSold += l.qty;
      const s = perItem[l.menuItemId] || (perItem[l.menuItemId] = { name: l.name, units: 0, revenue: 0 });
      s.units += l.qty;
      s.revenue += l.price * l.qty;
    }
  }

  const topItems = Object.values(perItem)
    .sort((a, b) => b.revenue - a.revenue)
    .slice(0, 8);

  // Daily buckets for the trend chart, oldest first.
  const buckets: { date: string; revenue: number }[] = [];
  for (let i = days - 1; i >= 0; i -= 1) {
    const day = new Date(Date.now() - i * 24 * 60 * 60 * 1000);
    const key = day.toISOString().slice(0, 10);
    buckets.push({ date: key, revenue: 0 });
  }
  const byDate = new Map(buckets.map((b) => [b.date, b]));
  for (const o of completed) {
    const key = new Date(o.completedAt || o.placedAt).toISOString().slice(0, 10);
    const bucket = byDate.get(key);
    if (bucket) bucket.revenue += o.total;
  }

  res.json({
    days,
    revenue,
    orders: completed.length,
    avgOrder: completed.length ? revenue / completed.length : 0,
    unitsSold,
    perChannel,
    topItems,
    buckets,
  });
}
