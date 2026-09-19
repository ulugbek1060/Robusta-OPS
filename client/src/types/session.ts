import type { Branch } from './branch';

export interface OwnerSession {
  role: 'owner';
  name: string;
}

export interface StaffSession {
  role: 'worker';
  name: string;
  workerId: string;
  /** The one branch this worker may open. */
  branchId: string;
  branch: Branch | null;
}
