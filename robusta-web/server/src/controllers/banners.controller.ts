import { readFile } from 'node:fs/promises';
import { randomBytes } from 'node:crypto';
import type { Request, Response } from 'express';
import { imageSize } from 'image-size';
import {
  Banner,
  BANNER_LANGS,
  MAX_ACTIVE_BANNERS,
  MAX_ALT,
  MAX_BANNERS,
  MIN_HEIGHT,
  MIN_WIDTH,
  type BannerLang,
} from '../models/Banner.js';
import { Branch } from '../models/Branch.js';
import { APP_VISIBLE_BRANCH, readBranchParam } from '../lib/branchVisibility.js';
import { removeUploadedFile, UPLOAD_ROUTE } from '../lib/upload.js';

/**
 * Home-screen banners (docs/banners.md): the owner manages them, the customer
 * app reads the live ones.
 */

type BannerState = 'active' | 'off' | 'scheduled' | 'expired' | 'nowhere';

type BannerRow = {
  id: string;
  image: string;
  images: Partial<Record<BannerLang, string>>;
  alt: string;
  active: boolean;
  startsAt: Date | null;
  endsAt: Date | null;
  branchIds: string[];
  sort: number;
};

class BadRequest extends Error {
  constructor(
    message: string,
    readonly code?: string
  ) {
    super(message);
  }
}

const NOT_FOUND = 'Banner not found';

function ownerName(req: Request): string {
  return req.owner?.name ?? 'owner';
}

/** The state the owner panel labels a banner with — the same rule the app list filters by. */
function stateOf(b: BannerRow, visibleBranches: Set<string>, now = new Date()): BannerState {
  if (!b.active) return 'off';
  if (b.startsAt && b.startsAt > now) return 'scheduled';
  if (b.endsAt && b.endsAt <= now) return 'expired';
  if (b.branchIds.length > 0 && !b.branchIds.some((id) => visibleBranches.has(id))) return 'nowhere';
  return 'active';
}

async function visibleBranchIds(): Promise<Set<string>> {
  const rows = await Branch.find(APP_VISIBLE_BRANCH, { id: 1, _id: 0 }).lean();
  return new Set(rows.map((r) => r.id as string));
}

/* — parsing (multipart fields arrive as strings, JSON bodies as values) — */

/** `undefined` = not sent, `null` = cleared. */
function readDate(v: unknown, field: string): Date | null | undefined {
  if (v === undefined) return undefined;
  if (v === null || v === '') return null;
  const d = new Date(String(v));
  if (Number.isNaN(d.getTime())) throw new BadRequest(`${field} is not a valid date.`);
  return d;
}

function readBool(v: unknown): boolean | undefined {
  if (v === undefined) return undefined;
  if (typeof v === 'boolean') return v;
  return v === 'true' || v === '1';
}

function readBranchIds(v: unknown): string[] | undefined {
  if (v === undefined) return undefined;
  let list: unknown = v;
  if (typeof v === 'string') {
    try {
      list = v.trim() === '' ? [] : JSON.parse(v);
    } catch {
      list = v.split(',');
    }
  }
  if (!Array.isArray(list) || list.some((x) => typeof x !== 'string')) throw new BadRequest('branchIds must be a list of branch ids.');
  return [...new Set((list as string[]).map((s) => s.trim()).filter(Boolean))];
}

function readAlt(v: unknown): string | undefined {
  if (v === undefined) return undefined;
  const alt = String(v ?? '').trim();
  if (alt.length > MAX_ALT) throw new BadRequest(`The description must be ${MAX_ALT} characters or fewer.`);
  return alt;
}

async function checkBranches(ids: string[]): Promise<void> {
  if (ids.length === 0) return;
  const found = await Branch.countDocuments({ id: { $in: ids } });
  if (found !== ids.length) throw new BadRequest('One of the chosen branches does not exist.');
}

function checkDates(startsAt: Date | null, endsAt: Date | null): void {
  if (startsAt && endsAt && endsAt <= startsAt) throw new BadRequest('The end must be after the start.');
}

async function checkActiveLimit(exceptId?: string): Promise<void> {
  const on = await Banner.countDocuments({ active: true, ...(exceptId ? { id: { $ne: exceptId } } : {}) });
  if (on >= MAX_ACTIVE_BANNERS) {
    throw new BadRequest(`At most ${MAX_ACTIVE_BANNERS} banners can be switched on. Switch another one off first.`, 'TOO_MANY_ACTIVE');
  }
}

/** The uploaded file must be big enough for a sharp banner on a large phone. */
async function checkImage(file: Express.Multer.File | undefined): Promise<string> {
  if (!file) throw new BadRequest('Choose a JPG, PNG or WebP image under 2MB.');
  const url = `${UPLOAD_ROUTE}/${file.filename}`;
  let size: { width?: number; height?: number };
  try {
    size = imageSize(await readFile(file.path));
  } catch {
    removeUploadedFile(url);
    throw new BadRequest('Could not read that upload.');
  }
  if (!size.width || !size.height || size.width < MIN_WIDTH || size.height < MIN_HEIGHT) {
    removeUploadedFile(url);
    throw new BadRequest(`The banner image must be at least ${MIN_WIDTH} × ${MIN_HEIGHT} pixels.`);
  }
  return url;
}

/** Turns a `BadRequest` into a 400; anything else is a real failure. */
function handled(fn: (req: Request, res: Response) => Promise<void>) {
  return async (req: Request, res: Response) => {
    try {
      await fn(req, res);
    } catch (err) {
      if (err instanceof BadRequest) {
        // Refused before anything was saved, so the upload must not linger.
        if (req.file) removeUploadedFile(`${UPLOAD_ROUTE}/${req.file.filename}`);
        res.status(400).json({ error: err.message, ...(err.code ? { code: err.code } : {}) });
        return;
      }
      throw err;
    }
  };
}

function filesOf(b: { image?: string | null; images?: Partial<Record<BannerLang, string | null>> | null }): string[] {
  return [b.image, ...BANNER_LANGS.map((l) => b.images?.[l])].filter((x): x is string => Boolean(x));
}

async function sendOne(res: Response, id: string): Promise<void> {
  const [banner, visible] = await Promise.all([Banner.findOne({ id }, { _id: 0 }).lean<BannerRow>(), visibleBranchIds()]);
  if (!banner) {
    res.status(404).json({ error: NOT_FOUND });
    return;
  }
  res.json({ ...banner, state: stateOf(banner, visible) });
}

/* — owner — */

/** `GET /owner/banners` — every banner in order, each with its state. Never paged: capped at MAX_BANNERS. */
export async function listBanners(_req: Request, res: Response) {
  const [docs, visible] = await Promise.all([Banner.find({}, { _id: 0 }).sort({ sort: 1, createdAt: 1 }).lean<BannerRow[]>(), visibleBranchIds()]);
  const now = new Date();
  res.json({
    docs: docs.map((b) => ({ ...b, state: stateOf(b, visible, now) })),
    maxActive: MAX_ACTIVE_BANNERS,
    max: MAX_BANNERS,
    minWidth: MIN_WIDTH,
    minHeight: MIN_HEIGHT,
  });
}

/** `POST /owner/banners` — multipart: `image` plus the fields. A banner never exists without its picture. */
export const createBanner = handled(async (req, res) => {
  if ((await Banner.countDocuments()) >= MAX_BANNERS) {
    throw new BadRequest(`There can be at most ${MAX_BANNERS} banners. Delete an old one first.`);
  }
  const body = req.body as Record<string, unknown>;
  const active = readBool(body.active) ?? true;
  const startsAt = readDate(body.startsAt, 'Start') ?? null;
  const endsAt = readDate(body.endsAt, 'End') ?? null;
  const branchIds = readBranchIds(body.branchIds) ?? [];
  const alt = readAlt(body.alt) ?? '';
  checkDates(startsAt, endsAt);
  await checkBranches(branchIds);
  if (active) await checkActiveLimit();
  const image = await checkImage(req.file);

  const last = await Banner.findOne({}, { sort: 1 }).sort({ sort: -1 }).lean();
  const id = `bnr-${randomBytes(4).toString('hex')}`;
  await Banner.create({
    id,
    image,
    alt,
    active,
    startsAt,
    endsAt,
    branchIds,
    sort: (last?.sort ?? -1) + 1,
    createdBy: ownerName(req),
    updatedBy: ownerName(req),
  });
  res.status(201);
  await sendOne(res, id);
});

/** `PATCH /owner/banners/:id` — `{ active?, startsAt?, endsAt?, branchIds?, alt? }`. */
export const updateBanner = handled(async (req, res) => {
  const existing = await Banner.findOne({ id: req.params.id }).lean<BannerRow>();
  if (!existing) {
    res.status(404).json({ error: NOT_FOUND });
    return;
  }
  const body = (req.body ?? {}) as Record<string, unknown>;
  const set: Record<string, unknown> = {};

  const active = readBool(body.active);
  if (active !== undefined) {
    if (active && !existing.active) await checkActiveLimit(existing.id);
    set.active = active;
  }
  const startsAt = readDate(body.startsAt, 'Start');
  const endsAt = readDate(body.endsAt, 'End');
  if (startsAt !== undefined) set.startsAt = startsAt;
  if (endsAt !== undefined) set.endsAt = endsAt;
  checkDates(startsAt === undefined ? existing.startsAt : startsAt, endsAt === undefined ? existing.endsAt : endsAt);

  const branchIds = readBranchIds(body.branchIds);
  if (branchIds !== undefined) {
    await checkBranches(branchIds);
    set.branchIds = branchIds;
  }
  const alt = readAlt(body.alt);
  if (alt !== undefined) set.alt = alt;

  await Banner.updateOne({ id: existing.id }, { $set: { ...set, updatedAt: new Date(), updatedBy: ownerName(req) } });
  await sendOne(res, existing.id);
});

/** `PUT /owner/banners/:id/image` and `/image/:lang` — the main picture or one language's. */
export const setBannerImage = handled(async (req, res) => {
  const lang = req.params.lang as BannerLang | undefined;
  if (lang !== undefined && !BANNER_LANGS.includes(lang)) throw new BadRequest('Unknown language.');
  const existing = await Banner.findOne({ id: req.params.id }).lean<BannerRow>();
  if (!existing) {
    if (req.file) removeUploadedFile(`${UPLOAD_ROUTE}/${req.file.filename}`);
    res.status(404).json({ error: NOT_FOUND });
    return;
  }
  const url = await checkImage(req.file);
  const field = lang ? `images.${lang}` : 'image';
  const old = lang ? existing.images?.[lang] : existing.image;
  await Banner.updateOne({ id: existing.id }, { $set: { [field]: url, updatedAt: new Date(), updatedBy: ownerName(req) } });
  removeUploadedFile(old);
  await sendOne(res, existing.id);
});

/** `DELETE /owner/banners/:id/image/:lang` — back to the main picture for that language. */
export const deleteBannerLangImage = handled(async (req, res) => {
  const lang = req.params.lang as BannerLang;
  if (!BANNER_LANGS.includes(lang)) throw new BadRequest('Unknown language.');
  const existing = await Banner.findOne({ id: req.params.id }).lean<BannerRow>();
  if (!existing) {
    res.status(404).json({ error: NOT_FOUND });
    return;
  }
  await Banner.updateOne({ id: existing.id }, { $set: { [`images.${lang}`]: '', updatedAt: new Date(), updatedBy: ownerName(req) } });
  removeUploadedFile(existing.images?.[lang]);
  await sendOne(res, existing.id);
});

/**
 * `PUT /owner/banners/order` — `{ ids }`, every banner exactly once. A list
 * that does not match (another tab added or deleted one) is refused with 409
 * so a stale screen cannot scramble the order.
 */
export const reorderBanners = handled(async (req, res) => {
  const ids = (req.body as { ids?: unknown })?.ids;
  if (!Array.isArray(ids) || ids.some((x) => typeof x !== 'string')) throw new BadRequest('ids must be a list of banner ids.');
  const all = (await Banner.find({}, { id: 1, _id: 0 }).lean()).map((b) => b.id as string);
  const sent = new Set(ids as string[]);
  if (sent.size !== ids.length || sent.size !== all.length || all.some((id) => !sent.has(id))) {
    res.status(409).json({ error: 'The banner list changed elsewhere. Reload and try again.', code: 'BANNERS_CHANGED' });
    return;
  }
  await Banner.bulkWrite((ids as string[]).map((id, sort) => ({ updateOne: { filter: { id }, update: { $set: { sort } } } })));
  await listBanners(req, res);
});

/** `DELETE /owner/banners/:id` — the banner and every picture it had. */
export async function deleteBanner(req: Request, res: Response) {
  const existing = await Banner.findOneAndDelete({ id: req.params.id }).lean();
  if (!existing) {
    res.status(404).json({ error: NOT_FOUND });
    return;
  }
  for (const file of filesOf(existing)) removeUploadedFile(file);
  res.json({ ok: true });
}

/* — customer app — */

/**
 * `GET /app/banners?branchId=` — the live banners, in order, at most
 * MAX_ACTIVE_BANNERS. Only `id`, `image` (already the reader's language) and
 * `alt` leave the server. Without a branch — or with one the app may not see —
 * only the every-branch banners are shown; a bad id is not worth a 404 here.
 */
export async function listAppBanners(req: Request, res: Response) {
  const branchId = (await readBranchParam(req)) ?? null;
  const now = new Date();
  const docs = await Banner.find(
    {
      active: true,
      $and: [
        { $or: [{ startsAt: null }, { startsAt: { $lte: now } }] },
        { $or: [{ endsAt: null }, { endsAt: { $gt: now } }] },
        branchId ? { $or: [{ branchIds: { $size: 0 } }, { branchIds: branchId }] } : { branchIds: { $size: 0 } },
      ],
    },
    { _id: 0, id: 1, image: 1, images: 1, alt: 1 }
  )
    .sort({ sort: 1, createdAt: 1 })
    .limit(MAX_ACTIVE_BANNERS)
    .lean<Pick<BannerRow, 'id' | 'image' | 'images' | 'alt'>[]>();

  const lang = req.lang as BannerLang;
  res.setHeader('Cache-Control', 'public, max-age=60');
  res.json({ docs: docs.map((b) => ({ id: b.id, image: b.images?.[lang] || b.image, alt: b.alt ?? '' })) });
}
