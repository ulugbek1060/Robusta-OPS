import fs from 'node:fs';
import path from 'node:path';
import dotenv from 'dotenv';
import mongoose from 'mongoose';
import { env } from '../config/env.js';
import { connectDb } from '../config/db.js';
import { Branch } from '../models/Branch.js';
import { Worker, hashPassword } from '../models/Worker.js';
import { MenuItem } from '../models/MenuItem.js';
import { Customer } from '../models/Customer.js';
import { Order } from '../models/Order.js';
import { ORDER_ID_BASE, pointsForTotal } from '../config/orders.js';
import { normalizePhone } from '../lib/phone.js';

/** One filial for now; add entries here to seed more. */
const branchesData = [
  { id: 'mill-lane', name: 'Mill Lane', address: '14 Mill Lane, Riverside', phone: '+998 71 200 10 14', lat: 41.31128, lng: 69.27968, opensAt: '07:00', closesAt: '21:00' },
];

/**
 * One chain-wide menu, served by every branch — with the coffee detail the
 * owner's Menu screen captures.
 */
const menuData = [
  { id: 'espresso', name: 'Espresso', category: 'Coffee' as const, price: 3.0, description: 'Double shot, pulled to order.', roast: 'Dark', origin: 'Brazil, Cerrado', caffeineMg: 128, calories: 5, prepMinutes: 2,
    ingredients: [{ name: 'Espresso beans', amount: '18 g' }, { name: 'Filtered water', amount: '36 ml' }] },
  { id: 'iced-cortado', name: 'Iced Cortado', category: 'Coffee' as const, price: 4.75, description: 'Equal parts espresso and steamed milk, over ice.', roast: 'Medium', origin: 'Colombia, Huila', caffeineMg: 130, calories: 90, prepMinutes: 3,
    ingredients: [{ name: 'Espresso', amount: '2 shots' }, { name: 'Whole milk', amount: '60 ml' }, { name: 'Ice', amount: '5 cubes' }] },
  { id: 'vanilla-flat-white', name: 'Vanilla Flat White', category: 'Coffee' as const, price: 5.85, description: 'Ristretto shots, silky micro-foam, house vanilla.', roast: 'Medium', origin: 'Guatemala, Antigua', caffeineMg: 145, calories: 170, prepMinutes: 4,
    ingredients: [{ name: 'Ristretto', amount: '2 shots' }, { name: 'Whole milk', amount: '160 ml' }, { name: 'House vanilla syrup', amount: '10 ml' }] },
  { id: 'honey-oat-latte', name: 'Honey Oat Latte', category: 'Coffee' as const, price: 5.5, description: 'Oat milk, wildflower honey, double espresso.', roast: 'Medium', origin: 'Ethiopia, Sidamo', caffeineMg: 150, calories: 220, prepMinutes: 4,
    ingredients: [{ name: 'Espresso', amount: '2 shots' }, { name: 'Oat milk', amount: '180 ml' }, { name: 'Wildflower honey', amount: '15 g' }] },
  { id: 'nitro-cold-brew', name: 'Nitro Cold Brew', category: 'Coffee' as const, price: 4.5, description: 'Nitrogen-infused, 18-hour steep.', roast: 'Dark', origin: 'Kenya, Nyeri', caffeineMg: 280, calories: 10, prepMinutes: 1,
    ingredients: [{ name: 'Cold brew concentrate', amount: '200 ml' }, { name: 'Nitrogen', amount: 'to pour' }] },
  { id: 'espresso-tonic', name: 'Espresso Tonic', category: 'Coffee' as const, price: 5.25, description: 'Espresso over tonic water and citrus.', roast: 'Light', origin: 'Ethiopia, Yirgacheffe', caffeineMg: 128, calories: 80, prepMinutes: 3,
    ingredients: [{ name: 'Espresso', amount: '2 shots' }, { name: 'Tonic water', amount: '150 ml' }, { name: 'Orange peel', amount: '1 twist' }] },
  { id: 'matcha-cloud', name: 'Matcha Cloud', category: 'Tea' as const, price: 6.0, description: 'Ceremonial matcha, whipped oat foam.', origin: 'Japan, Uji', caffeineMg: 70, calories: 190, prepMinutes: 4,
    ingredients: [{ name: 'Ceremonial matcha', amount: '4 g' }, { name: 'Oat milk', amount: '150 ml' }, { name: 'Cane sugar', amount: '8 g' }] },
  { id: 'cardamom-bun', name: 'Cardamom Bun', category: 'Pastry' as const, price: 3.5, description: 'Laminated dough, cardamom sugar.', calories: 320, prepMinutes: 1,
    ingredients: [{ name: 'Laminated dough', amount: '1 piece' }, { name: 'Ground cardamom', amount: '2 g' }, { name: 'Pearl sugar', amount: '5 g' }] },
  { id: 'almond-croissant', name: 'Almond Croissant', category: 'Pastry' as const, price: 4.25, description: 'Twice-baked, almond cream filling.', calories: 410, prepMinutes: 1,
    ingredients: [{ name: 'Croissant', amount: '1' }, { name: 'Almond cream', amount: '40 g' }, { name: 'Flaked almonds', amount: '8 g' }] },
  { id: 'avocado-toast', name: 'Avocado Toast', category: 'Food' as const, price: 8.5, description: 'Sourdough, smashed avocado, chili flake.', calories: 430, prepMinutes: 7,
    ingredients: [{ name: 'Sourdough', amount: '2 slices' }, { name: 'Avocado', amount: '1' }, { name: 'Chili flakes', amount: 'a pinch' }, { name: 'Lemon', amount: '1/4' }] },
];

/** Staff sign in with the phone number, so every one of these is unique. */
const workersData = [
  { branchId: 'mill-lane', name: 'Dilnoza Karimova', phone: '+998 90 111 22 01', role: 'manager' as const, password: 'parol123' },
  { branchId: 'mill-lane', name: 'Bekzod Rashidov', phone: '+998 90 111 22 02', role: 'barista' as const, password: 'parol123' },
  { branchId: 'mill-lane', name: 'Nilufar Tosheva', phone: '+998 90 111 22 03', role: 'barista' as const, password: 'parol123' },
];

const customersBase = [
  { slug: 'mira-okonkwo', name: 'Mira Okonkwo', phone: '+1 555 010 2201', email: 'mira.okonkwo@example.com' },
  { slug: 'theo-vance', name: 'Theo Vance', phone: '+1 555 010 2202', email: 'theo.vance@example.com' },
  { slug: 'ada-ferreira', name: 'Ada Ferreira', phone: '+1 555 010 2203', email: 'ada.ferreira@example.com' },
  { slug: 'kofi-mensah', name: 'Kofi Mensah', phone: '+1 555 010 2204', email: 'kofi.mensah@example.com' },
  { slug: 'ines-ruiz', name: 'Ines Ruiz', phone: '+1 555 010 2205', email: 'ines.ruiz@example.com' },
  { slug: 'sam-oduya', name: 'Sam Oduya', phone: '+1 555 010 2206', email: 'sam.oduya@example.com' },
  { slug: 'lena-brandt', name: 'Lena Brandt', phone: '+1 555 010 2207', email: 'lena.brandt@example.com' },
  { slug: 'priya-nandan', name: 'Priya Nandan', phone: '+1 555 010 2208', email: 'priya.nandan@example.com' },
];

const CHANNEL_CHOICES = ['app', 'kiosk', 'counter'] as const;

function pick<T>(arr: readonly T[]): T {
  return arr[Math.floor(Math.random() * arr.length)];
}

function money(n: number): number {
  return Math.round(n * 100) / 100;
}

type SeedCustomer = { id: string; branchId: string; name: string; phone: string; email: string; loyaltyPoints: number };

// One global ticket sequence, so #1041 identifies one ticket chain-wide.
let ticketSeq = ORDER_ID_BASE;
function nextTicketId(): string {
  ticketSeq += 1;
  return String(ticketSeq);
}

function randomLines() {
  const count = 1 + Math.floor(Math.random() * 2);
  const chosen = new Set<string>();
  const lines = [];
  while (chosen.size < count) {
    const item = pick(menuData);
    if (chosen.has(item.id)) continue;
    chosen.add(item.id);
    const qty = 1 + Math.floor(Math.random() * 2);
    lines.push({ menuItemId: item.id, name: item.name, qty, price: item.price });
  }
  return lines;
}

/** ~45 days of trading per branch, so Analytics and customer profiles fill in. */
function buildHistory(branchId: string, customers: SeedCustomer[]) {
  const orders: Record<string, unknown>[] = [];

  for (let daysAgo = 45; daysAgo >= 1; daysAgo -= 1) {
    const ordersToday = Math.floor(Math.random() * 4); // 0-3 orders/day
    for (let n = 0; n < ordersToday; n += 1) {
      const placedAt = new Date(Date.now() - daysAgo * 24 * 60 * 60 * 1000 - Math.floor(Math.random() * 8) * 60 * 60 * 1000);
      const customer = Math.random() < 0.85 ? pick(customers) : null;
      const lines = randomLines();
      const total = money(lines.reduce((a, l) => a + l.price * l.qty, 0));
      const cancelled = Math.random() < 0.08;

      orders.push({
        id: nextTicketId(),
        branchId,
        channel: pick(CHANNEL_CHOICES),
        customerId: customer?.id,
        customerName: customer?.name || 'Walk-in',
        customerPhone: customer?.phone || '',
        status: cancelled ? 'cancelled' : 'completed',
        lines,
        total,
        placedAt,
        readyAt: cancelled ? undefined : new Date(placedAt.getTime() + 4 * 60 * 1000),
        completedAt: cancelled ? undefined : new Date(placedAt.getTime() + 9 * 60 * 1000),
      });
    }
  }

  return orders;
}

/** The queue on screen right now at one branch. */
function buildLiveQueue(branchId: string, customers: SeedCustomer[]) {
  const minutesAgo = (m: number) => new Date(Date.now() - m * 60 * 1000);
  const plan = [
    { status: 'ready' as const, mins: 24 },
    { status: 'ready' as const, mins: 11 },
    { status: 'new' as const, mins: 6 },
    { status: 'new' as const, mins: 3 },
    { status: 'new' as const, mins: 1 },
  ];

  return plan.map((t) => {
    const customer = pick(customers);
    const lines = randomLines();
    const total = money(lines.reduce((a, l) => a + l.price * l.qty, 0));
    const placedAt = minutesAgo(t.mins + (t.status === 'ready' ? 9 : 0));
    return {
      id: nextTicketId(),
      branchId,
      channel: pick(CHANNEL_CHOICES),
      customerId: customer.id,
      customerName: customer.name,
      customerPhone: customer.phone,
      status: t.status,
      lines,
      total,
      placedAt,
      readyAt: t.status === 'ready' ? minutesAgo(t.mins) : undefined,
    };
  });
}

async function seed() {
  await connectDb();

  // Earlier schemas indexed customer phone globally and scoped menu items by
  // branch. Both are gone, so stale indexes are dropped before the new ones
  // are built.
  for (const model of [Branch, Worker, MenuItem, Customer, Order]) {
    await model.collection.dropIndexes().catch(() => undefined);
  }

  await Promise.all([Branch.deleteMany({}), Worker.deleteMany({}), MenuItem.deleteMany({}), Customer.deleteMany({}), Order.deleteMany({})]);

  await Branch.insertMany(branchesData.map((b) => ({ ...b, isOpen: true })));
  console.log(`[seed] created ${branchesData.length} branches`);

  const workers = await Promise.all(
    workersData.map(async (w, i) => ({
      id: `${w.branchId}-worker-${i + 1}`,
      name: w.name,
      phone: normalizePhone(w.phone),
      passwordHash: await hashPassword(w.password),
      role: w.role,
      branchId: w.branchId,
      active: true,
    }))
  );
  await Worker.insertMany(workers);
  console.log(`[seed] created ${workers.length} workers`);

  // One menu for the whole chain.
  await MenuItem.insertMany(menuData.map((m) => ({ ...m, available: true })));
  console.log(`[seed] created ${menuData.length} chain-wide menu items`);

  let customerCount = 0;
  let orderCount = 0;
  const pointsByCustomer = new Map<string, number>();

  for (const branch of branchesData) {
    // A customer is per-branch, so the same person at two filials is two
    // records with two loyalty balances.
    const chosen = customersBase.slice(0, 5 + Math.floor(Math.random() * 4));
    const customers: SeedCustomer[] = chosen.map((c) => ({
      id: `${branch.id}-${c.slug}`,
      branchId: branch.id,
      name: c.name,
      phone: c.phone,
      email: c.email,
      loyaltyPoints: 0,
    }));
    await Customer.insertMany(customers);
    customerCount += customers.length;

    const history = buildHistory(branch.id, customers);
    const live = buildLiveQueue(branch.id, customers);
    await Order.insertMany([...history, ...live]);
    orderCount += history.length + live.length;

    // Credit loyalty for every completed ticket, mirroring what the status
    // route does one ticket at a time in normal operation.
    for (const o of history) {
      if (o.status !== 'completed' || !o.customerId) continue;
      const id = o.customerId as string;
      pointsByCustomer.set(id, (pointsByCustomer.get(id) || 0) + pointsForTotal(o.total as number));
    }
  }

  for (const [customerId, points] of pointsByCustomer) {
    await Customer.updateOne({ id: customerId }, { $inc: { loyaltyPoints: points } });
  }

  console.log(`[seed] inserted ${customerCount} customers, ${orderCount} tickets`);
  console.log(`[seed] credited loyalty for ${pointsByCustomer.size} customers`);

  console.log('\n[seed] staff sign-in (landing page — phone + password):');
  for (const w of workersData) {
    console.log(`  ${w.branchId.padEnd(12)} ${w.phone.padEnd(20)} ${w.password}  (${w.role} — ${w.name})`);
  }
  reportOwnerSignIn();

  await mongoose.disconnect();
}

const PLACEHOLDER_PASSWORDS = ['change-me', 'PUT-A-STRONG-OWNER-PASSWORD-HERE'];

/**
 * The owner is not a database record — sign-in compares against OWNER_PHONE and
 * OWNER_PASSWORD as the server loads them — so the seed cannot create one. It
 * prints what the server will accept instead, and flags the usual reasons the
 * login is refused.
 */
function reportOwnerSignIn() {
  const pw = env.ownerPassword;
  const masked = pw.length <= 2 ? '*'.repeat(pw.length) : `${pw[0]}${'*'.repeat(pw.length - 2)}${pw[pw.length - 1]}`;

  console.log('\n[seed] owner sign-in (/owner — not stored in the database, read from the environment):');
  console.log(`  phone     ${env.ownerPhone}  (type the full number, country code included)`);
  console.log(`  password  ${masked}  (${pw.length} characters)`);

  const warnings: string[] = [];
  if (PLACEHOLDER_PASSWORDS.includes(pw)) {
    warnings.push('OWNER_PASSWORD is still the placeholder value — set a real one in server/.env.');
  }
  if (pw !== pw.trim()) {
    warnings.push('OWNER_PASSWORD starts or ends with whitespace, which is easy to miss when typing it.');
  }

  // dotenv never overwrites a variable already in the environment, so a stale
  // export in the shell (or an env pm2 cached from an earlier start) silently
  // wins over the file.
  const envFile = path.resolve(process.cwd(), '.env');
  if (fs.existsSync(envFile)) {
    const fromFile = dotenv.parse(fs.readFileSync(envFile));
    for (const key of ['OWNER_PHONE', 'OWNER_PASSWORD'] as const) {
      if (fromFile[key] !== undefined && fromFile[key] !== process.env[key]) {
        warnings.push(`${key} in the environment differs from ${envFile} and overrides it. Unset it (and use \`pm2 restart robusta --update-env\`).`);
      }
    }
  } else {
    warnings.push(`No .env at ${envFile} — the owner values came from the shell environment.`);
  }

  for (const w of warnings) console.log(`  WARNING   ${w}`);
  console.log('  The running server only picks up .env changes after `pm2 restart robusta`.\n');
}

seed().catch((err) => {
  console.error('[seed] failed', err);
  process.exit(1);
});
