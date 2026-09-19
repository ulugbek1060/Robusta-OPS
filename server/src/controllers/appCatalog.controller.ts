import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';
import { MENU_CATEGORIES, MenuItem } from '../models/MenuItem.js';
import { andFilters, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';

// What the app may see of a menu item. `available` and `archived` are absent on
// purpose: everything served here is orderable, so they would always be the
// same value.
const ITEM_FIELDS = {
  _id: 0,
  id: 1,
  name: 1,
  category: 1,
  price: 1,
  description: 1,
  roast: 1,
  origin: 1,
  caffeineMg: 1,
  calories: 1,
  prepMinutes: 1,
  ingredients: 1,
  imageUrl: 1,
};

/** Only what can be ordered right now. */
const ORDERABLE = { available: true, archived: { $ne: true } };

export async function listBranches(_req: Request, res: Response) {
  const branches = await Branch.find(
    { archived: { $ne: true } },
    { _id: 0, id: 1, name: 1, address: 1, phone: 1, lat: 1, lng: 1, opensAt: 1, closesAt: 1, isOpen: 1 }
  )
    .sort({ name: 1, id: 1 })
    .lean();
  res.json({ docs: branches });
}

/**
 * The chain-wide menu — the same catalogue at every branch, so there is no
 * branch parameter. `imageUrl` is a path on this API (`/uploads/…`), to be
 * joined onto the API's base URL by the app.
 */
export async function listMenu(req: Request, res: Response) {
  const category =
    typeof req.query.category === 'string' && (MENU_CATEGORIES as readonly string[]).includes(req.query.category)
      ? { category: req.query.category }
      : null;
  const filter = andFilters(ORDERABLE, category, searchFilter(req.query.search, ['name', 'category', 'origin']));
  res.json(await paginate(MenuItem, filter, readPageQuery(req), { projection: ITEM_FIELDS, sort: { category: 1, name: 1, _id: 1 } }));
}

export async function getMenuItem(req: Request, res: Response) {
  const item = await MenuItem.findOne({ id: req.params.id, ...ORDERABLE }, ITEM_FIELDS).lean();
  if (!item) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }
  res.json(item);
}
