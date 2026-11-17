import { randomUUID } from 'node:crypto';
import { BranchStock } from '../models/BranchStock.js';
import { StockMove, type StockReason } from '../models/StockMove.js';
import { Product } from '../models/Product.js';
import { GRIND_IDS, GRIND_LABELS, isGrindId, type GrindId } from './grind.js';

/**
 * Shelf products at a branch (docs/products.md): what is sold there, at what
 * price, and how many are left. Every change to a shelf count goes through
 * here, is conditional (so two tills cannot sell the last bag twice) and
 * writes a StockMove.
 *
 *   free = qty − reserved
 *
 * `reserved` is held by accepted app tickets until they are handed over.
 */

/** "Low" in the app and the panels: fewer than this many left. */
export const LOW_STOCK = 3;

export interface StockRow {
  branchId: string;
  productId: string;
  variantId: string;
  qty: number;
  reserved: number;
  price: number | null;
  listed: boolean;
  /** Average cost of one unit; null = not known (docs/shop-cost-and-reports.md). */
  avgCost?: number | null;
}

export interface ShelfVariant {
  id: string;
  label: string;
  weightG?: number | null;
  price: number;
  sku?: string;
  barcode?: string;
  enabled?: boolean;
}

export interface ShelfProduct {
  id: string;
  name: string;
  category: string;
  active?: boolean;
  archived?: boolean;
  grindOptions?: string[];
  variants: ShelfVariant[];
  imageUrls?: string[];
}

export const stockKey = (productId: string, variantId: string) => `${productId}~${variantId}`;

export function freeOf(row: Pick<StockRow, 'qty' | 'reserved'> | null | undefined): number {
  return row ? Math.max(0, row.qty - row.reserved) : 0;
}

/** The branch's rows by `productId~variantId`; all of them, or only for [productIds]. */
export async function loadStock(branchId: string, productIds?: string[]): Promise<Map<string, StockRow>> {
  const rows = await BranchStock.find({ branchId, ...(productIds ? { productId: { $in: productIds } } : {}) }, { _id: 0 }).lean<StockRow[]>();
  return new Map(rows.map((r) => [stockKey(r.productId, r.variantId), r]));
}

/** The variant's price at the branch: its own when the owner set one, else the chain's. */
export function priceAt(variant: Pick<ShelfVariant, 'price'>, row: Pick<StockRow, 'price'> | null | undefined): number {
  return typeof row?.price === 'number' && row.price > 0 ? row.price : variant.price;
}

/** On sale at all — before counting what is on the shelf. */
export function onSale(product: Pick<ShelfProduct, 'active' | 'archived'>, variant: Pick<ShelfVariant, 'enabled'>, row: Pick<StockRow, 'listed'> | null | undefined): boolean {
  return product.active !== false && product.archived !== true && variant.enabled !== false && row?.listed !== false;
}

export type GrindChoice = { ok: true; grind: GrindId | null } | { ok: false };

/**
 * The grind of a product line. Products without grind options take none
 * (`whole` is accepted and ignored). With options, the default is whole beans
 * when offered, else the first option.
 */
export function chooseGrind(product: Pick<ShelfProduct, 'grindOptions'>, requested: unknown): GrindChoice {
  const options = (product.grindOptions ?? []).filter(isGrindId);
  const blank = requested === undefined || requested === null || requested === '';
  if (options.length === 0) return blank || requested === 'whole' ? { ok: true, grind: null } : { ok: false };
  if (blank) return { ok: true, grind: options.includes('whole') ? 'whole' : options[0] };
  return isGrindId(requested) && options.includes(requested) ? { ok: true, grind: requested } : { ok: false };
}

/** The grind options in their fixed order. */
export function orderedGrinds(options: unknown): GrindId[] {
  const set = new Set(Array.isArray(options) ? options.filter(isGrindId) : []);
  return GRIND_IDS.filter((g) => set.has(g));
}

export function grindLine(id: GrindId) {
  return { id, label: GRIND_LABELS[id].en };
}

/* — moving stock — */

export interface Need {
  productId: string;
  variantId: string;
  qty: number;
  productName?: string;
  variantLabel?: string;
  /** Sales: what the customer pays for one unit. */
  unitPrice?: number;
}

export interface Actor {
  /** A worker id, or 'owner'. */
  by: string;
  byName: string;
}

/** Lines of the same variant added up (two grinds of one bag are one shelf item). */
function combine(needs: Need[]): Need[] {
  const out = new Map<string, Need>();
  for (const n of needs) {
    const key = stockKey(n.productId, n.variantId);
    const prev = out.get(key);
    out.set(key, prev ? { ...prev, qty: prev.qty + n.qty } : { ...n });
  }
  return [...out.values()];
}

/** The product lines of a ticket, as shelf needs. */
export function needsOf(lines: { kind?: string | null; productId?: string | null; name: string; qty: number; price: number; variant?: { id: string; label: string } | null }[]): Need[] {
  return lines
    .filter((l) => l.kind === 'product' && l.productId && l.variant?.id)
    .map((l) => ({ productId: l.productId!, variantId: l.variant!.id, qty: l.qty, productName: l.name, variantLabel: l.variant!.label, unitPrice: l.price }));
}

const hasFree = (n: number) => ({ $expr: { $gte: [{ $subtract: ['$qty', '$reserved'] }, n] } });

export type Shortage = { ok: true } | { ok: false; short: Need & { free: number } };

async function shortageOf(branchId: string, need: Need): Promise<Shortage> {
  const row = await BranchStock.findOne({ branchId, productId: need.productId, variantId: need.variantId }, { _id: 0 }).lean<StockRow>();
  return { ok: false, short: { ...need, free: row && row.listed !== false ? freeOf(row) : 0 } };
}

/**
 * Holds the goods of an accepted app ticket. All or nothing: if one variant is
 * short, whatever was already held is let go again.
 */
export async function reserve(branchId: string, needs: Need[]): Promise<Shortage> {
  const done: Need[] = [];
  for (const need of combine(needs)) {
    const r = await BranchStock.updateOne(
      { branchId, productId: need.productId, variantId: need.variantId, listed: { $ne: false }, ...hasFree(need.qty) },
      { $inc: { reserved: need.qty }, $set: { updatedAt: new Date() } }
    );
    if (r.modifiedCount === 0) {
      await release(branchId, done);
      return shortageOf(branchId, need);
    }
    done.push(need);
  }
  return { ok: true };
}

/** Lets go of a hold (the ticket was cancelled before hand-over). */
export async function release(branchId: string, needs: Need[]): Promise<void> {
  for (const need of combine(needs)) {
    await BranchStock.updateOne({ branchId, productId: need.productId, variantId: need.variantId }, [
      { $set: { reserved: { $max: [0, { $subtract: ['$reserved', need.qty] }] }, updatedAt: '$$NOW' } },
    ]);
  }
}

interface MoveExtra {
  orderId?: string;
  note?: string;
  unitCost?: number | null;
  unitPrice?: number;
  channel?: string;
  supplier?: string;
  invoiceNo?: string;
}

/**
 * The average cost after [n] units arrive at [unitCost] each, as a pipeline
 * expression over the row before the change. Unknown price: unchanged. No
 * known average, or nothing on the shelf: the new price is the average.
 */
function averagedCost(n: number, unitCost: number | null | undefined) {
  if (unitCost === null || unitCost === undefined) return { $ifNull: ['$avgCost', null] };
  const qty = { $max: [0, { $ifNull: ['$qty', 0] }] };
  return {
    $cond: [
      { $or: [{ $eq: [{ $ifNull: ['$avgCost', null] }, null] }, { $lte: [qty, 0] }] },
      unitCost,
      { $round: [{ $divide: [{ $add: [{ $multiply: [qty, '$avgCost'] }, n * unitCost] }, { $add: [qty, n] }] }, 0] },
    ],
  };
}

/** Units arrive (a receipt, or a sale given back): count and average cost in one write. */
async function addUnits(branchId: string, need: Need, unitCost: number | null | undefined) {
  return BranchStock.findOneAndUpdate(
    { branchId, productId: need.productId, variantId: need.variantId },
    [
      {
        $set: {
          avgCost: averagedCost(need.qty, unitCost),
          qty: { $add: [{ $ifNull: ['$qty', 0] }, need.qty] },
          reserved: { $ifNull: ['$reserved', 0] },
          listed: { $ifNull: ['$listed', true] },
          price: { $ifNull: ['$price', null] },
          updatedAt: '$$NOW',
        },
      },
    ],
    { new: true, upsert: true, projection: { _id: 0 } }
  ).lean<StockRow>();
}

async function record(branchId: string, need: Need, delta: number, qtyAfter: number, reason: StockReason, actor: Actor, extra: MoveExtra = {}) {
  const unitCost = typeof extra.unitCost === 'number' ? extra.unitCost : null;
  await StockMove.create({
    id: randomUUID(),
    branchId,
    productId: need.productId,
    variantId: need.variantId,
    productName: need.productName ?? '',
    variantLabel: need.variantLabel ?? '',
    delta,
    qtyAfter,
    reason,
    by: actor.by,
    byName: actor.byName,
    ...extra,
    unitCost,
    costTotal: unitCost === null ? null : unitCost * delta,
  });
}

/**
 * The goods of a ticket leave the shelf. An accepted app ticket takes them
 * from its own hold; a counter ticket (`fromHold: false`) takes them from what
 * is free, all or nothing.
 */
export async function consume(branchId: string, needs: Need[], opts: { fromHold: boolean; orderId: string; actor: Actor; channel?: string }): Promise<Shortage> {
  const done: { need: Need; qtyAfter: number; unitCost: number | null }[] = [];
  for (const need of combine(needs)) {
    let row: StockRow | null;
    if (opts.fromHold) {
      row = await BranchStock.findOneAndUpdate(
        { branchId, productId: need.productId, variantId: need.variantId },
        [
          {
            $set: {
              qty: { $max: [0, { $subtract: ['$qty', need.qty] }] },
              reserved: { $max: [0, { $subtract: ['$reserved', need.qty] }] },
              updatedAt: '$$NOW',
            },
          },
        ],
        { new: true, projection: { _id: 0 } }
      ).lean<StockRow>();
    } else {
      row = await BranchStock.findOneAndUpdate(
        { branchId, productId: need.productId, variantId: need.variantId, listed: { $ne: false }, ...hasFree(need.qty) },
        { $inc: { qty: -need.qty }, $set: { updatedAt: new Date() } },
        { new: true, projection: { _id: 0 } }
      ).lean<StockRow>();
      if (!row) {
        // Put back what this ticket already took.
        for (const d of done) await BranchStock.updateOne({ branchId, productId: d.need.productId, variantId: d.need.variantId }, { $inc: { qty: d.need.qty } });
        return shortageOf(branchId, need);
      }
    }
    done.push({ need, qtyAfter: row?.qty ?? 0, unitCost: row?.avgCost ?? null });
  }
  // The sale keeps what it earned and what it cost, for the reports.
  for (const d of done) {
    await record(branchId, d.need, -d.need.qty, d.qtyAfter, 'sale', opts.actor, {
      orderId: opts.orderId,
      unitCost: d.unitCost,
      unitPrice: d.need.unitPrice,
      channel: opts.channel,
    });
  }
  return { ok: true };
}

/**
 * Goods that left the shelf come back (a completed counter ticket cancelled by
 * staff), at the cost they were sold at, so the average is undone too.
 */
export async function giveBack(branchId: string, needs: Need[], opts: { orderId: string; actor: Actor; channel?: string }): Promise<void> {
  const sold = await StockMove.find({ branchId, orderId: opts.orderId, reason: 'sale' }, { _id: 0, productId: 1, variantId: 1, unitCost: 1 }).lean();
  for (const need of combine(needs)) {
    const unitCost = sold.find((m) => m.productId === need.productId && m.variantId === need.variantId)?.unitCost ?? null;
    const row = await addUnits(branchId, need, unitCost);
    await record(branchId, need, need.qty, row?.qty ?? need.qty, 'return', opts.actor, {
      orderId: opts.orderId,
      unitCost,
      unitPrice: need.unitPrice,
      channel: opts.channel,
    });
  }
}

export type ShelfChange =
  | { ok: true; row: StockRow }
  | { ok: false; status: number; error: string; code: string; free?: number; reserved?: number };

/**
 * A manual change at the branch: goods arrived (`receive`), were thrown away
 * (`writeoff`), or were counted (`adjust` to an exact number).
 */
export async function changeShelf(
  branchId: string,
  need: Need,
  reason: 'receive' | 'writeoff' | 'adjust',
  actor: Actor,
  note: string,
  receipt: { unitCost?: number | null; supplier?: string; invoiceNo?: string } = {}
): Promise<ShelfChange> {
  const where = { branchId, productId: need.productId, variantId: need.variantId };
  let row: StockRow | null = null;
  let delta = 0;

  let unitCost: number | null = null;
  if (reason === 'receive') {
    row = await addUnits(branchId, need, receipt.unitCost);
    delta = need.qty;
    unitCost = receipt.unitCost ?? null;
  } else if (reason === 'writeoff') {
    row = await BranchStock.findOneAndUpdate({ ...where, ...hasFree(need.qty) }, { $inc: { qty: -need.qty }, $set: { updatedAt: new Date() } }, { new: true, projection: { _id: 0 } }).lean<StockRow>();
    if (!row) {
      const cur = await BranchStock.findOne(where, { _id: 0 }).lean<StockRow>();
      return { ok: false, status: 409, error: 'There are not that many on the shelf that are not held for orders.', code: 'NOT_ENOUGH_STOCK', free: freeOf(cur) };
    }
    delta = -need.qty;
    unitCost = row.avgCost ?? null;
  } else {
    // A count can only be accepted if it still covers what is held for orders.
    const before = await BranchStock.findOneAndUpdate(
      { ...where, reserved: { $lte: need.qty } },
      { $set: { qty: need.qty, updatedAt: new Date() }, $setOnInsert: { reserved: 0, listed: true, price: null } },
      { new: false, upsert: true, projection: { _id: 0 } }
    )
      .lean<StockRow>()
      .catch((err: { code?: number }) => {
        // A duplicate key here means the row exists but holds more than the count.
        if (err?.code === 11000) return 'held' as const;
        throw err;
      });
    if (before === 'held') {
      const cur = await BranchStock.findOne(where, { _id: 0 }).lean<StockRow>();
      return { ok: false, status: 409, error: 'That count is lower than what is held for accepted orders.', code: 'BELOW_RESERVED', reserved: cur?.reserved ?? 0 };
    }
    delta = need.qty - (before?.qty ?? 0);
    row = await BranchStock.findOne(where, { _id: 0 }).lean<StockRow>();
    unitCost = row?.avgCost ?? null;
  }

  if (delta !== 0) {
    await record(branchId, need, delta, row?.qty ?? 0, reason, actor, {
      note,
      unitCost,
      ...(reason === 'receive' ? { supplier: receipt.supplier ?? '', invoiceNo: receipt.invoiceNo ?? '' } : {}),
    });
  }
  return { ok: true, row: row! };
}

/**
 * The owner corrects a variant's average cost at a branch (a wrong receipt
 * price, or the first cost of stock taken before costs were kept). The old
 * moves stay as they were; this one records the new cost.
 */
export async function fixCost(branchId: string, need: Need, unitCost: number, actor: Actor, note: string): Promise<StockRow> {
  const row = await BranchStock.findOneAndUpdate(
    { branchId, productId: need.productId, variantId: need.variantId },
    { $set: { avgCost: unitCost, updatedAt: new Date() }, $setOnInsert: { qty: 0, reserved: 0, listed: true, price: null } },
    { new: true, upsert: true, projection: { _id: 0 } }
  ).lean<StockRow>();
  await record(branchId, need, 0, row!.qty, 'cost_fix', actor, { note, unitCost });
  return row!;
}

/** Product name and variant label for a need, so the history reads on its own. */
export async function labelled(need: Need): Promise<Need | null> {
  const product = await Product.findOne({ id: need.productId }, { _id: 0, name: 1, variants: 1 }).lean();
  const variant = product?.variants.find((v) => v.id === need.variantId);
  if (!product || !variant) return null;
  return { ...need, productName: product.name, variantLabel: variant.label };
}
