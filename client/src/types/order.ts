/** `pending`: a mobile-app ticket waiting for staff to accept it. */
export type OrderStatus = 'pending' | 'new' | 'ready' | 'completed' | 'cancelled';
export type CancelReason = 'declined' | 'timeout' | 'staff';
export type Channel = 'app' | 'kiosk' | 'counter';

export interface OrderLine {
  menuItemId: string;
  name: string;
  qty: number;
  price: number;
  /** The size it was sold in; absent for one-price items. */
  size?: { id: string; label: string; volumeMl?: number };
}

/** "Latte (M)", or just the name when the line has no size. */
export function lineName(l: Pick<OrderLine, 'name' | 'size'>): string {
  return l.size ? `${l.name} (${l.size.label})` : l.name;
}

export interface Order {
  id: string;
  channel: Channel;
  customerId?: string;
  customerName: string;
  customerPhone: string;
  note: string;
  status: OrderStatus;
  lines: OrderLine[];
  total: number;
  placedAt: string;
  readyAt?: string;
  completedAt?: string;
  /** Pending tickets only: when the time to accept runs out. */
  acceptBy?: string;
  acceptedAt?: string;
  cancelReason?: CancelReason;
  /** App tickets: 'asap' (make now) or 'scheduled' (a time the customer chose). */
  pickupMode?: 'asap' | 'scheduled';
  /** When it should be ready (docs/pickup-time.md). */
  pickupAt?: string;
}
