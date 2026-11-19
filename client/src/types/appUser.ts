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
}
