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

function branchHeaders(): Record<string, string> {
  return activeBranchId ? { 'x-branch-id': activeBranchId } : {};
}

async function unwrap<T>(res: Response): Promise<T> {
  const data = await res.json().catch(() => null);
  if (!res.ok) {
    throw new Error((data as { error?: string } | null)?.error || `Request failed (${res.status})`);
  }
  return data as T;
}

export async function request<T>(path: string, options?: RequestInit): Promise<T> {
  const res = await fetch(`/api${path}`, {
    credentials: 'include',
    ...options,
    headers: {
      'Content-Type': 'application/json',
      ...branchHeaders(),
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
export async function requestForm<T>(path: string, body: FormData): Promise<T> {
  const res = await fetch(`/api${path}`, {
    method: 'POST',
    credentials: 'include',
    headers: branchHeaders(),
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
