export type OrderStatus = 'new' | 'ready' | 'completed' | 'cancelled';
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
}
