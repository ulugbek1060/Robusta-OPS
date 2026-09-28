import { Schema, model } from 'mongoose';
import { Order } from '../models/Order.js';
import { ORDER_ID_BASE } from '../config/orders.js';

/**
 * Ticket numbers run across the whole chain. They used to come from
 * `countDocuments() + 1`, which hands the same number to orders placed in the
 * same instant; a burst of app orders then ran out of retries. One counter
 * document bumped with `$inc` gives every caller a different number.
 */
const counterSchema = new Schema({ _id: { type: String, required: true }, seq: { type: Number, required: true } }, { versionKey: false });
const Counter = model('Counter', counterSchema);

const TICKET = 'ticket';

/**
 * Raises the counter to at least the highest ticket number already stored.
 * Needed on a database that predates the counter, or after the counter was
 * lost; `$max` means it never moves the counter backwards.
 */
export async function syncTicketCounter(): Promise<void> {
  const [row] = await Order.aggregate<{ max: number | null }>([
    { $group: { _id: null, max: { $max: { $convert: { input: '$id', to: 'long', onError: null, onNull: null } } } } },
  ]);
  const highest = Math.max(ORDER_ID_BASE, Number(row?.max ?? 0));
  await Counter.updateOne({ _id: TICKET }, { $max: { seq: highest } }, { upsert: true });
}

export async function nextTicketId(): Promise<string> {
  let doc = await Counter.findOneAndUpdate({ _id: TICKET }, { $inc: { seq: 1 } }, { new: true }).lean();
  if (!doc) {
    await syncTicketCounter();
    doc = await Counter.findOneAndUpdate({ _id: TICKET }, { $inc: { seq: 1 } }, { new: true }).lean();
  }
  return String(doc!.seq);
}
