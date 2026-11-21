import type { Request, Response } from 'express';
import { Branch } from '../models/Branch.js';
import { BranchMenuItem } from '../models/BranchMenuItem.js';
import { MENU_CATEGORIES, MenuItem } from '../models/MenuItem.js';
import { UPLOAD_ROUTE, removeUploadedFile } from '../lib/upload.js';
import { andFilters, paginate, readPageQuery, searchFilter } from '../lib/pagination.js';
import { oneOf } from '../lib/parse.js';
import { readLimit, topSellers } from '../lib/topSellers.js';
import { appSizes } from '../lib/sizes.js';
import { asOverride, branchMenuRow, loadOverrides, menuScope, patchOverride, saveOverride } from '../lib/branchMenu.js';

/* — the branch's logo and background photo — */

const IMAGE_FIELDS = { logo: 'logoUrl', cover: 'coverUrl' } as const;
type ImageKind = keyof typeof IMAGE_FIELDS;

function notFound(res: Response) {
  res.status(404).json({ error: 'Branch not found' });
}

/** `POST /owner/branches/:id/logo|cover` (field `image`): replaces it, deleting the old file. */
export function setBranchImage(kind: ImageKind) {
  const field = IMAGE_FIELDS[kind];
  return async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Choose a JPG, PNG or WebP image under 2MB.' });
      return;
    }
    const url = `${UPLOAD_ROUTE}/${file.filename}`;
    const existing = await Branch.findOne({ id: req.params.id }).lean();
    if (!existing) {
      removeUploadedFile(url);
      notFound(res);
      return;
    }
    const branch = await Branch.findOneAndUpdate({ id: req.params.id }, { $set: { [field]: url } }, { new: true, projection: { _id: 0 } }).lean();
    removeUploadedFile(existing[field]);
    res.json(branch);
  };
}

/** `DELETE /owner/branches/:id/logo|cover`. */
export function deleteBranchImage(kind: ImageKind) {
  const field = IMAGE_FIELDS[kind];
  return async (req: Request, res: Response) => {
    const existing = await Branch.findOne({ id: req.params.id }).lean();
    if (!existing) {
      notFound(res);
      return;
    }
    const branch = await Branch.findOneAndUpdate({ id: req.params.id }, { $set: { [field]: '' } }, { new: true, projection: { _id: 0 } }).lean();
    removeUploadedFile(existing[field]);
    res.json(branch);
  };
}

/* — the branch's menu and prices — */

async function liveBranch(id: string) {
  return Branch.findOne({ id, archived: { $ne: true } }, { _id: 0, id: 1, name: 1 }).lean();
}

/**
 * `GET /owner/branches/:id/menu` — the chain catalogue as this branch sells it,
 * paged like `/menu`. `?changed=true` lists only items the branch overrides.
 */
export async function listBranchMenu(req: Request, res: Response) {
  const branch = await liveBranch(req.params.id);
  if (!branch) {
    notFound(res);
    return;
  }
  const category = oneOf(MENU_CATEGORIES, req.query.category) ? req.query.category : null;
  const changedOnly = req.query.changed === 'true' || req.query.changed === '1';
  const changedIds = changedOnly ? (await BranchMenuItem.find({ branchId: branch.id }, { menuItemId: 1 }).lean()).map((d) => d.menuItemId) : null;

  const filter = andFilters(
    { archived: { $ne: true } },
    // The chain items and this branch's own; not other branches'.
    menuScope(branch.id),
    category ? { category } : null,
    changedIds ? { id: { $in: changedIds } } : null,
    searchFilter(req.query.q, ['name', 'category', 'origin'])
  );
  type Row = Parameters<typeof branchMenuRow>[0];
  const page = await paginate<Row>(MenuItem, filter, readPageQuery(req), { sort: { category: 1, name: 1, _id: 1 } });
  const overrides = await loadOverrides(branch.id, page.docs.map((d) => d.id));
  res.json({ ...page, docs: page.docs.map((d) => branchMenuRow(d, overrides.get(d.id) ?? null)) });
}

/**
 * `PATCH /owner/branches/:id/menu/:itemId` — `{ listed?, price?, sizes?: [{ id, enabled?, price? }] }`.
 * A `null` price returns to the chain price. Answers the updated row.
 */
export async function updateBranchMenuItem(req: Request, res: Response) {
  const branch = await liveBranch(req.params.id);
  if (!branch) {
    notFound(res);
    return;
  }
  const item = await MenuItem.findOne({ id: req.params.itemId, archived: { $ne: true }, ...menuScope(branch.id) }, { _id: 0 }).lean();
  if (!item) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }
  const current = (await loadOverrides(branch.id, [item.id])).get(item.id) ?? null;
  const next = patchOverride(current, (req.body ?? {}) as Record<string, unknown>);
  if (!next.ok) {
    res.status(400).json({ error: next.error });
    return;
  }
  const saved = await saveOverride(branch.id, item.id, next.value);
  res.json(branchMenuRow(item, saved));
}

/** `DELETE /owner/branches/:id/menu/:itemId` — back to the chain's settings. */
export async function resetBranchMenuItem(req: Request, res: Response) {
  const branch = await liveBranch(req.params.id);
  if (!branch) {
    notFound(res);
    return;
  }
  const item = await MenuItem.findOne({ id: req.params.itemId }, { _id: 0 }).lean();
  if (!item) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }
  await BranchMenuItem.deleteOne({ branchId: branch.id, menuItemId: item.id });
  res.json(branchMenuRow(item, null));
}

/**
 * `POST /owner/branches/:id/menu/copy-from/:otherId` — this branch's menu
 * becomes a copy of the other's: its own overrides are replaced by the other's.
 */
export async function copyBranchMenu(req: Request, res: Response) {
  const branch = await liveBranch(req.params.id);
  const source = await Branch.findOne({ id: req.params.otherId }, { id: 1 }).lean();
  if (!branch || !source) {
    notFound(res);
    return;
  }
  if (branch.id === source.id) {
    res.status(400).json({ error: 'Choose a different branch to copy from.' });
    return;
  }
  const docs = await BranchMenuItem.find({ branchId: source.id }, { _id: 0 }).lean();
  await BranchMenuItem.deleteMany({ branchId: branch.id });
  if (docs.length > 0) {
    await BranchMenuItem.insertMany(docs.map((d) => ({ ...d, branchId: branch.id, updatedAt: new Date() })));
  }
  res.json({ ok: true, copied: docs.length });
}

/**
 * `GET /owner/menu/:id/branches` — one chain item at every live branch: sold
 * there or not, and at what price. For the item's detail panel.
 */
export async function itemAtBranches(req: Request, res: Response) {
  const item = await MenuItem.findOne({ id: req.params.id }, { _id: 0 }).lean();
  if (!item) {
    res.status(404).json({ error: 'Menu item not found' });
    return;
  }
  // A branch's own item is sold at that branch only.
  const branches = await Branch.find({ archived: { $ne: true }, ...(item.branchId ? { id: item.branchId } : {}) }, { _id: 0, id: 1, name: 1 })
    .sort({ name: 1, id: 1 })
    .lean();
  const docs = await BranchMenuItem.find({ menuItemId: item.id }, { _id: 0 }).lean();
  const byBranch = new Map(docs.map((d) => [d.branchId, asOverride(d)]));
  res.json({
    docs: branches.map((b) => ({ branchId: b.id, branchName: b.name, ...branchMenuRow(item, byBranch.get(b.id) ?? null) })),
  });
}

/**
 * `GET /owner/top-sellers?branchId=&limit=` — the best sellers of the last 30
 * days, chain-wide or at one branch, at its prices. While too little has sold,
 * the list is topped up with the system's random picks of the day
 * (`reason: 'pick'`), as the app shows it.
 */
export async function listTopSellers(req: Request, res: Response) {
  const raw = typeof req.query.branchId === 'string' && req.query.branchId ? req.query.branchId : null;
  if (raw && !(await liveBranch(raw))) {
    notFound(res);
    return;
  }
  const rows = await topSellers({ branchId: raw, limit: readLimit(req.query.limit) });
  res.json({
    docs: rows.map(({ item, sold, reason }) => ({
      id: item.id,
      name: item.name,
      category: item.category,
      imageUrl: item.imageUrl ?? '',
      price: item.price,
      sizes: appSizes(item),
      sold,
      reason,
    })),
  });
}
