export const WORKER_ROLES = ['manager', 'barista'] as const;
export type WorkerRole = (typeof WORKER_ROLES)[number];

export interface Worker {
  id: string;
  name: string;
  /** Digits only — this is what they sign in with. */
  phone: string;
  role: WorkerRole;
  branchId: string;
  active: boolean;
  createdAt?: string;
}
