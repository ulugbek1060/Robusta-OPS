/** Someone signed up in the mobile app, as the owner's list shows them. */
export interface AppUser {
  id: string;
  /** Digits only, e.g. 998901234567. */
  phone: string;
  fullName: string;
  /** 'YYYY-MM-DD', or null until the profile is filled in. */
  birthDate: string | null;
  profileComplete: boolean;
  createdAt: string;
  /** Tickets placed from the app, at any branch. */
  orders: number;
  lastOrderAt: string | null;
  /** Frozen by the owner: signed out, and cannot sign in until unfrozen. */
  frozen: boolean;
  frozenAt: string | null;
  frozenReason: string;
  frozenBy: string;
}

/** One person in full, as the detail dialog shows them. */
export interface AppUserDetail extends AppUser {
  /** Devices that get notifications. */
  devices: number;
  recentOrders: { id: string; branchId: string; branchName: string; status: string; total: number; placedAt: string }[];
}

/** What the owner can correct. */
export interface AppUserPatch {
  fullName: string;
  birthDate: string;
  phone: string;
}
