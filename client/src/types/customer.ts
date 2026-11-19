export interface Customer {
  id: string;
  name: string;
  phone: string;
  email: string;
  loyaltyPoints: number;
  createdAt: string;
}

/** Worked out on the server from the branch's orders (list and detail routes). */
export interface CustomerStats {
  orderCount: number;
  /** Completed tickets only. */
  spent: number;
  lastOrderAt: string | null;
}

export type CustomerRow = Customer & Partial<CustomerStats>;
