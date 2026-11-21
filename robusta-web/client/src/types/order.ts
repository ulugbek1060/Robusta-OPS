/** `pending`: a mobile-app ticket waiting for staff to accept it. */
export type OrderStatus = 'pending' | 'new' | 'ready' | 'completed' | 'cancelled';
export type CancelReason = 'declined' | 'timeout' | 'staff';
export type Channel = 'app' | 'kiosk' | 'counter';

export interface OrderLine {
  /** 'product' for a shelf product (docs/products.md). */
  kind?: 'menu' | 'product';
  /** On a product line, the product id again. */
  menuItemId: string;
  productId?: string;
  variant?: { id: string; label: string; weightG?: number };
  grind?: { id: string; label: string };
  name: string;
  qty: number;
  price: number;
  /** The size it was sold in; absent for one-price items. */
  size?: { id: string; label: string; volumeMl?: number };
}

/**
 * "Latte (M)", "Brazil Santos (250 g · For espresso)", or just the name. Pass
 * [grindLabel] to show the grind in the interface language.
 */
export function lineName(l: Pick<OrderLine, 'name' | 'size' | 'variant' | 'grind'>, grindLabel?: (id: string) => string): string {
  if (l.variant) {
    const grind = l.grind && l.grind.id !== 'whole' ? (grindLabel ? grindLabel(l.grind.id) : l.grind.label) : '';
    return `${l.name} (${[l.variant.label, grind].filter(Boolean).join(' · ')})`;
  }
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
  /** Shelf goods: 'reserved' once accepted, 'consumed' once handed over. */
  stock?: 'reserved' | 'consumed';
}
