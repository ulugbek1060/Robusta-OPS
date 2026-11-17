export interface Branch {
  id: string;
  name: string;
  address: string;
  phone: string;
  /**
   * Where the shop is. Stored only as a complete pair, and `null` in a patch
   * clears it — so both are optional and nullable here.
   */
  lat?: number | null;
  lng?: number | null;
  opensAt: string;
  closesAt: string;
  isOpen: boolean;
  /** Paths under /uploads on the API: a square logo and a wide background photo. */
  logoUrl?: string;
  coverUrl?: string;
  /** A short text about the branch, up to 500 characters. */
  bio?: string;
  /**
   * False: hidden from the customer app (list, page, cart, new orders) while
   * staff keep working in it. Absent on old records means active.
   */
  active?: boolean;
  archived?: boolean;
  createdAt?: string;
}

export const MAX_BIO = 500;

/** The branch's logo or background photo. */
export type BranchImageKind = 'logo' | 'cover';

/** False only when the owner switched the branch inactive. */
export function isActiveBranch(b: Pick<Branch, 'active'>): boolean {
  return b.active !== false;
}
