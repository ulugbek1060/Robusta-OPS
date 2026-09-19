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
  archived?: boolean;
  createdAt?: string;
}
