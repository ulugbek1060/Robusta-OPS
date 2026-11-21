import { getLang } from '../i18n/lang';

/**
 * The one fetch layer both apps share.
 *
 * Owner and staff cookies are separate and set by the server, so nothing here
 * carries credentials explicitly — the browser sends whichever it holds for
 * this origin, and the server decides what that permits.
 */

/**
 * Which branch the `/admin` calls act on.
 *
 * A worker never sets this — the server reads their branch from their cookie,
 * so it cannot be widened from the client. It is the owner, who belongs to no
 * single filial, that names the branch they are inspecting.
 */
let activeBranchId: string | null = null;

export function setActiveBranch(id: string | null): void {
  activeBranchId = id;
}

export function getActiveBranch(): string | null {
  return activeBranchId;
}

/**
 * The branch, plus the interface language — the server answers its error
 * messages in whichever language the person has picked.
 */
function baseHeaders(): Record<string, string> {
  return { 'Accept-Language': getLang(), ...(activeBranchId ? { 'x-branch-id': activeBranchId } : {}) };
}

/** A refused request. `code` is the server's machine-readable reason, when it sent one. */
export class ApiError extends Error {
  constructor(
    message: string,
    readonly status: number,
    readonly code?: string,
    readonly body?: unknown
  ) {
    super(message);
  }
}

/** What to show for a failed call: the server's message, or `fallback` for anything unexpected. */
export function errorMessage(err: unknown, fallback: string): string {
  return err instanceof Error ? err.message : fallback;
}

async function unwrap<T>(res: Response): Promise<T> {
  const data = await res.json().catch(() => null);
  if (!res.ok) {
    const body = data as { error?: string; code?: string } | null;
    throw new ApiError(body?.error || `Request failed (${res.status})`, res.status, body?.code, data);
  }
  return data as T;
}

export async function request<T>(path: string, options?: RequestInit): Promise<T> {
  const res = await fetch(`/api${path}`, {
    credentials: 'include',
    ...options,
    headers: {
      'Content-Type': 'application/json',
      ...baseHeaders(),
      ...(options?.headers as Record<string, string> | undefined),
    },
  });
  return unwrap<T>(res);
}

/**
 * A multipart POST, for file uploads.
 *
 * Deliberately sets no `Content-Type`: the browser has to add it itself so it
 * can include the multipart boundary. Setting it by hand breaks the upload.
 */
export async function requestForm<T>(path: string, body: FormData, method: 'POST' | 'PUT' = 'POST'): Promise<T> {
  const res = await fetch(`/api${path}`, {
    method,
    credentials: 'include',
    headers: baseHeaders(),
    body,
  });
  return unwrap<T>(res);
}

/** Shared shape for a paged request: page/limit, or `all` for the whole set. */
export interface PageParams {
  page?: number;
  limit?: number;
  all?: boolean;
  q?: string;
}
