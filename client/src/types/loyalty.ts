/** Loyalty points (docs/loyalty-points.md). */

export const POINTS_REASONS = ['opening', 'earn', 'manual', 'redeem', 'refund', 'signup', 'birthday', 'expire'] as const;
export type PointsReason = (typeof POINTS_REASONS)[number];

/** One change to a customer's balance. */
export interface PointsMove {
  id: string;
  branchId: string;
  customerId: string;
  customerName: string;
  delta: number;
  balanceAfter: number;
  reason: PointsReason;
  orderId?: string;
  /** The rule a ticket earned under. */
  rule?: { earnPer: number };
  by: string;
  byName: string;
  note: string;
  at: string;
}

export interface LoyaltyRules {
  enabled: boolean;
  /** How many sum buy one point. */
  earnPer: number;
}

export interface LoyaltySettings extends LoyaltyRules {
  updatedAt?: string;
  updatedBy?: string;
  defaults: LoyaltyRules;
  limits: { earnPer: { min: number; max: number } };
}

export interface PointsMismatch {
  customerId: string;
  branchId: string;
  name: string;
  balance: number;
  history: number;
}

export interface PointsQuery {
  page?: number;
  limit?: number;
  branchId?: string;
  customerId?: string;
  reason?: string;
  from?: string;
  to?: string;
}
