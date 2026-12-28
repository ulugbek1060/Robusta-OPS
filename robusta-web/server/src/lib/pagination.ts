import { digitsPattern } from './phone.js';
import type { Request } from 'express';
// The plugin declares PaginateModel/PaginateOptions/PaginateResult by augmenting
// the mongoose module, so they are imported from 'mongoose' — the side-effect
// import below is what pulls that augmentation into scope.
import 'mongoose-paginate-v2';
import type { Model, PaginateModel, PaginateOptions, PaginateResult } from 'mongoose';

export const DEFAULT_LIMIT = 25;
export const MAX_LIMIT = 200;

export interface PageQuery {
  page: number;
  limit: number;
  /** True when the caller explicitly asked for every row (exports, dashboards). */
  all: boolean;
}

/** Read `?page`, `?limit` and `?all` off a request. */
export function readPageQuery(req: Request): PageQuery {
  const all = req.query.all === 'true' || req.query.all === '1';
  const rawPage = Number(req.query.page);
  const rawLimit = Number(req.query.limit);

  const page = Number.isFinite(rawPage) && rawPage >= 1 ? Math.floor(rawPage) : 1;
  const limit = Number.isFinite(rawLimit) && rawLimit >= 1 ? Math.min(Math.floor(rawLimit), MAX_LIMIT) : DEFAULT_LIMIT;

  return { page, limit, all };
}

/** The envelope every paginated list responds with. */
export interface Page<T> {
  docs: T[];
  page: number;
  limit: number;
  totalDocs: number;
  totalPages: number;
  hasPrevPage: boolean;
  hasNextPage: boolean;
}

/**
 * Run a paginated query and return a consistent envelope.
 *
 * NOTE: always pass a `sort` ending in a unique field (`_id`). Paging over a
 * non-unique sort key lets documents move between pages as the reader advances.
 */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export async function paginate<T>(
  model: Model<any>,
  filter: Record<string, unknown>,
  query: PageQuery,
  options: Omit<PaginateOptions, 'page' | 'limit' | 'pagination'> = {}
): Promise<Page<T>> {
  const paginated = model as unknown as PaginateModel<T>;

  const result = (await paginated.paginate(filter, {
    projection: { _id: 0 },
    lean: true,
    leanWithId: false,
    ...options,
    ...(query.all ? { pagination: false } : { page: query.page, limit: query.limit }),
  })) as PaginateResult<T>;

  return {
    docs: result.docs,
    page: result.page ?? 1,
    limit: query.all ? result.totalDocs : result.limit,
    totalDocs: result.totalDocs,
    totalPages: result.totalPages ?? 1,
    hasPrevPage: result.hasPrevPage ?? false,
    hasNextPage: result.hasNextPage ?? false,
  };
}

/** Build a case-insensitive OR across the given fields for a `?q=` search. */
export function searchFilter(term: unknown, fields: string[]): Record<string, unknown> | null {
  if (typeof term !== 'string' || term.trim() === '') return null;
  const safe = term.trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const rx = new RegExp(safe, 'i');
  // A number is found however it is spaced: "901234567" matches "+998 90 123 45 67".
  const digits = /^[\d\s()+-]+$/.test(term) ? term.replace(/\D/g, '') : '';
  const phoneRx = digits ? new RegExp(digitsPattern(digits)) : rx;
  return { $or: fields.map((f) => ({ [f]: /phone$/i.test(f) ? phoneRx : rx })) };
}

/** `?scope=archived` lists only archived rows, `?scope=all` everything, anything else the live ones. */
export function archivedScope(scope: unknown): Record<string, unknown> | null {
  if (scope === 'archived') return { archived: true };
  if (scope === 'all') return null;
  return { archived: { $ne: true } };
}

/** Merge filter fragments, dropping the ones that did not apply. */
export function andFilters(...parts: (Record<string, unknown> | null | undefined)[]): Record<string, unknown> {
  const active = parts.filter(Boolean) as Record<string, unknown>[];
  if (active.length === 0) return {};
  if (active.length === 1) return active[0];
  return { $and: active };
}
