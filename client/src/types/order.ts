/** `pending`: a mobile-app ticket waiting for staff to accept it. */
export type OrderStatus = 'pending' | 'new' | 'ready' | 'completed' | 'cancelled';
export type CancelReason = 'declined' | 'timeout' | 'staff';
export type Channel = 'app' | 'kiosk' | 'counter';

export interface OrderLine {
  menuItemId: string;
  name: string;
  qty: number;
  price: number;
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
}
