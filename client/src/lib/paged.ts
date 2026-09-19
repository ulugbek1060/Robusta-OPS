/** The envelope every paginated list endpoint responds with (server §pagination). */
export interface Page<T> {
  docs: T[];
  page: number;
  limit: number;
  totalDocs: number;
  totalPages: number;
  hasPrevPage: boolean;
  hasNextPage: boolean;
}

export const EMPTY_PAGE: Page<never> = {
  docs: [],
  page: 1,
  limit: 0,
  totalDocs: 0,
  totalPages: 1,
  hasPrevPage: false,
  hasNextPage: false,
};

/** Turn a params object into a query string, dropping empty values. */
export function qs(params: Record<string, string | number | boolean | undefined>): string {
  const search = new URLSearchParams();
  for (const [k, v] of Object.entries(params)) {
    if (v === undefined || v === '' || v === false) continue;
    search.set(k, String(v));
  }
  const s = search.toString();
  return s ? `?${s}` : '';
}
