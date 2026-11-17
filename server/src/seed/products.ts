import { Product } from '../models/Product.js';
import { BranchStock } from '../models/BranchStock.js';
import { StockMove } from '../models/StockMove.js';
import { randomUUID } from 'node:crypto';

/** The shop's demo shelf (docs/products.md): beans, ground coffee, drip bags, capsules. */
export const productsData = [
  {
    id: 'ethiopia-yirgacheffe',
    name: 'Ethiopia Yirgacheffe',
    category: 'beans',
    description: 'Bright and floral, for filter and light espresso.',
    origin: 'Ethiopia, Yirgacheffe',
    process: 'washed',
    roast: 'Light',
    arabicaPercent: 100,
    tasteNotes: ['jasmine', 'bergamot', 'lemon'],
    scaScore: 86,
    grindOptions: ['whole', 'espresso', 'filter', 'french_press', 'turka'],
    variants: [
      { id: '250g', label: '250 g', weightG: 250, price: 145000, defaultCost: 90000, sku: 'ETH-250', barcode: '4780000000017', enabled: true },
      { id: '1kg', label: '1 kg', weightG: 1000, price: 520000, defaultCost: 322000, sku: 'ETH-1000', barcode: '4780000000024', enabled: true },
    ],
  },
  {
    id: 'brazil-santos',
    name: 'Brazil Santos',
    category: 'beans',
    description: 'Chocolate and nuts. Our house espresso base.',
    origin: 'Brazil, Santos',
    process: 'natural',
    roast: 'Medium',
    arabicaPercent: 100,
    tasteNotes: ['chocolate', 'hazelnut'],
    scaScore: 82,
    grindOptions: ['whole', 'espresso', 'moka', 'turka'],
    variants: [
      { id: '250g', label: '250 g', weightG: 250, price: 115000, defaultCost: 71000, sku: 'BRA-250', barcode: '4780000000031', enabled: true },
      { id: '500g', label: '500 g', weightG: 500, price: 215000, defaultCost: 133000, sku: 'BRA-500', barcode: '4780000000048', enabled: true },
      { id: '1kg', label: '1 kg', weightG: 1000, price: 399000, defaultCost: 247000, sku: 'BRA-1000', barcode: '4780000000055', enabled: true },
    ],
  },
  {
    id: 'house-blend-ground',
    name: 'House Blend, ground',
    category: 'ground',
    description: 'Ground for a turka or a moka pot.',
    origin: 'Brazil, Colombia, Vietnam',
    roast: 'Dark',
    arabicaPercent: 70,
    tasteNotes: ['cocoa', 'caramel'],
    variants: [{ id: '250g', label: '250 g', weightG: 250, price: 89000, defaultCost: 55000, sku: 'HB-G-250', barcode: '4780000000062', enabled: true }],
  },
  {
    id: 'drip-bags-colombia',
    name: 'Drip bags, Colombia',
    category: 'drip',
    description: 'Filter coffee in a cup: hang the bag, pour 180 ml of water.',
    origin: 'Colombia, Huila',
    process: 'washed',
    roast: 'Medium',
    arabicaPercent: 100,
    tasteNotes: ['red apple', 'caramel'],
    variants: [
      { id: '5pcs', label: '5 pcs', weightG: 60, price: 59000, defaultCost: 37000, sku: 'DRIP-5', barcode: '4780000000079', enabled: true },
      { id: '10pcs', label: '10 pcs', weightG: 120, price: 109000, defaultCost: 68000, sku: 'DRIP-10', barcode: '4780000000086', enabled: true },
    ],
  },
  {
    id: 'capsules-intenso',
    name: 'Capsules Intenso',
    category: 'capsules',
    description: 'Nespresso-compatible capsules.',
    roast: 'Dark',
    tasteNotes: ['dark chocolate'],
    variants: [{ id: '10pcs', label: '10 pcs', weightG: 55, price: 75000, defaultCost: 46000, sku: 'CAP-10', barcode: '4780000000093', enabled: true }],
  },
];

/** Starting counts per variant; a couple are low or empty so the "low" and "sold out" states show. */
const STARTING: Record<string, number> = {
  'ethiopia-yirgacheffe~250g': 12,
  'ethiopia-yirgacheffe~1kg': 2,
  'brazil-santos~250g': 20,
  'brazil-santos~500g': 8,
  'brazil-santos~1kg': 4,
  'house-blend-ground~250g': 15,
  'drip-bags-colombia~5pcs': 10,
  'drip-bags-colombia~10pcs': 0,
  'capsules-intenso~10pcs': 6,
};

const DAY = 24 * 60 * 60 * 1000;

/**
 * Stocks every branch and writes 30 days of history behind it: an opening
 * receipt with its cost, then sales spread over the days (price, cost and
 * channel on each), so turnover and statistics have something to show
 * (docs/shop-cost-and-reports.md). Counts end at STARTING.
 */
export async function seedProducts(branchIds: string[]) {
  for (const model of [Product, BranchStock, StockMove]) await model.collection.dropIndexes().catch(() => undefined);
  await Promise.all([Product.deleteMany({}), BranchStock.deleteMany({}), StockMove.deleteMany({})]);
  await Product.insertMany(productsData);

  const rows = [];
  const moves = [];
  const now = Date.now();
  let seed = 11;
  const rand = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  for (const branchId of branchIds) {
    for (const p of productsData) {
      for (const v of p.variants) {
        const end = STARTING[`${p.id}~${v.id}`] ?? 5;
        const sold = Math.floor(rand() * 14);
        const cost = (v as { defaultCost?: number }).defaultCost ?? Math.round(v.price * 0.6);
        let qty = end + sold;
        const base = { branchId, productId: p.id, variantId: v.id, productName: p.name, variantLabel: v.label, by: 'owner', byName: 'Seed' };
        if (qty > 0) {
          moves.push({ ...base, id: randomUUID(), delta: qty, qtyAfter: qty, reason: 'receive', unitCost: cost, costTotal: cost * qty, supplier: 'Coffee Import LLC', invoiceNo: 'YX-0001', note: 'Opening stock', at: new Date(now - 31 * DAY) });
        }
        // The sales, one unit at a time on random days of the last month.
        const days = Array.from({ length: sold }, () => Math.floor(rand() * 30)).sort((a, b) => b - a);
        for (const d of days) {
          qty -= 1;
          const at = new Date(now - d * DAY - Math.floor(rand() * 8 * 60 * 60 * 1000));
          moves.push({ ...base, id: randomUUID(), delta: -1, qtyAfter: qty, reason: 'sale', unitCost: cost, costTotal: -cost, unitPrice: v.price, channel: rand() < 0.4 ? 'app' : 'counter', at });
        }
        rows.push({ branchId, productId: p.id, variantId: v.id, qty: end, reserved: 0, price: null, listed: true, avgCost: cost });
      }
    }
  }
  await BranchStock.insertMany(rows);
  await StockMove.insertMany(moves);
  console.log(`[seed] created ${productsData.length} shop products, stock and 30 days of shop history at ${branchIds.length} branch(es)`);
}
