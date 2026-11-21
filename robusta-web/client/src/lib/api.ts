import type { Order, OrderStatus } from '../types/order';
import type { MenuItem, SizeId } from '../types/menuItem';
import type { Customer, CustomerRow, CustomerStats } from '../types/customer';
import type { Branch } from '../types/branch';
import { getActiveBranch, request, requestForm, type PageParams } from './http';
import { qs, type Page } from './paged';
import type { PointsMove, PointsQuery } from '../types/loyalty';
import type { ReportQuery, ShelfProduct, ShopStats, StockMove, StockRow, TurnoverReport } from '../types/product';

export type { PageParams };

export interface AnalyticsSummary {
  days: number;
  revenue: number;
  orders: number;
  avgOrder: number;
  unitsSold: number;
  perChannel: Record<Order['channel'], { orders: number; revenue: number }>;
  topItems: { name: string; units: number; revenue: number }[];
  /** Shelf products, apart from drinks (docs/products.md). */
  shop?: { revenue: number; units: number; topProducts: { name: string; units: number; revenue: number }[] };
  buckets: { date: string; revenue: number }[];
}

/** A counter ticket as the dialog sends it. Prices are looked up on the server. */
export interface NewOrderPayload {
  channel: string;
  customerName: string;
  customerPhone: string;
  note?: string;
  lines: ({ menuItemId: string; qty: number; sizeId?: string } | { kind: 'product'; productId: string; variantId: string; qty: number; grind?: string })[];
}

export type ShelfMove = 'receive' | 'writeoff' | 'adjust';

export type CustomerPatch = Partial<Pick<Customer, 'name' | 'phone' | 'email'>>;

/**
 * The inside of one branch — the queue, menu, customers and settings.
 *
 * Both apps use this: a worker against their own filial, the owner against
 * whichever one they opened. Which branch that is comes from the session
 * cookie or the active-branch header, never from these call sites. Sign-in
 * itself lives in `staffApi` and `ownerApi`.
 */
export const api = {
  listOrders: (params: PageParams & { status?: OrderStatus; channel?: string; days?: number; from?: string; to?: string } = {}) =>
    request<Page<Order>>(`/admin/orders${qs({ ...params })}`),
  /**
   * What the Live orders board needs: every open ticket plus anything placed or
   * completed since `since` (local midnight) — not the branch's whole history.
   */
  liveOrders: (since: Date) => request<Page<Order>>(`/admin/orders${qs({ all: true, live: since.toISOString() })}`).then((p) => p.docs),
  /** How many orders match, without downloading them. */
  countOrders: (params: { status?: OrderStatus } = {}) =>
    request<Page<Order>>(`/admin/orders${qs({ ...params, limit: 1 })}`).then((p) => p.totalDocs),
  /**
   * Live feed of this branch's tickets as they are placed or change status.
   * EventSource cannot send headers, so the owner's branch goes in the query;
   * a worker's comes from their cookie as usual.
   */
  orderStream: () => {
    const branch = getActiveBranch();
    return new EventSource(`/api/admin/orders/stream${branch ? `?branchId=${encodeURIComponent(branch)}` : ''}`, { withCredentials: true });
  },
  createOrder: (payload: NewOrderPayload) =>
    request<Order>('/admin/orders', { method: 'POST', body: JSON.stringify(payload) }),
  setOrderStatus: (id: string, status: OrderStatus) => request<Order>(`/admin/orders/${id}/status`, { method: 'PATCH', body: JSON.stringify({ status }) }),

  listMenu: (params: PageParams & { scope?: string } = {}) => request<Page<MenuItem>>(`/admin/menu${qs({ ...params })}`),
  allMenu: () => request<Page<MenuItem>>('/admin/menu?all=true&scope=all').then((p) => p.docs),
  createMenuItem: (patch: Partial<MenuItem>) => request<MenuItem>('/admin/menu', { method: 'POST', body: JSON.stringify(patch) }),
  updateMenuItem: (id: string, patch: Partial<MenuItem>) => request<MenuItem>(`/admin/menu/${id}`, { method: 'PATCH', body: JSON.stringify(patch) }),
  deleteMenuItem: (id: string) => request<{ ok: true }>(`/admin/menu/${id}`, { method: 'DELETE' }),
  /** The item's photo (JPG/PNG/WebP under 2MB), replacing any it had. */
  uploadMenuImage: (id: string, file: File) => {
    const body = new FormData();
    body.append('image', file);
    return requestForm<MenuItem>(`/admin/menu/${id}/image`, body);
  },
  removeMenuImage: (id: string) => request<MenuItem>(`/admin/menu/${id}/image`, { method: 'DELETE' }),
  /** Switches one size (S/M/L) of an item on or off. */
  setSizeEnabled: (id: string, sizeId: SizeId, enabled: boolean) =>
    request<MenuItem>(`/admin/menu/${id}/sizes/${sizeId}`, { method: 'PATCH', body: JSON.stringify({ enabled }) }),

  listCustomers: (params: PageParams = {}) => request<Page<CustomerRow>>(`/admin/customers${qs({ ...params })}`),
  /** The customer, their latest 50 tickets, and totals over all of them. */
  getCustomer: (id: string) => request<{ customer: Customer; orders: Order[]; stats: CustomerStats }>(`/admin/customers/${id}`),
  updateCustomer: (id: string, patch: CustomerPatch) =>
    request<Customer>(`/admin/customers/${id}`, { method: 'PATCH', body: JSON.stringify(patch) }),
  /** A manual correction; `note` (why) is required and lands in the points history. */
  adjustPoints: (id: string, delta: number, note: string) =>
    request<Customer>(`/admin/customers/${id}/points`, { method: 'POST', body: JSON.stringify({ delta, note }) }),
  /** This branch's points history; pass `customerId` for one customer's. */
  pointsMoves: (q: PointsQuery = {}) => request<Page<PointsMove>>(`/admin/loyalty/moves${qs({ ...q })}`),

  analyticsSummary: (days: number) => request<AnalyticsSummary>(`/admin/analytics/summary?days=${days}`),

  getStore: () => request<Branch>('/admin/store'),
  updateStore: (patch: Partial<Branch>) => request<Branch>('/admin/store', { method: 'PUT', body: JSON.stringify(patch) }),

  /* — the shelf (docs/products.md) — */
  shelf: (params: { q?: string; category?: string; low?: boolean } = {}) =>
    request<{ docs: ShelfProduct[]; lowStock: number; canSeeCosts?: boolean }>(`/admin/products${qs({ ...params })}`),
  byBarcode: (code: string) => request<{ product: ShelfProduct; variantId: string }>(`/admin/products/by-barcode/${encodeURIComponent(code)}`),
  /** Goods arrived (`receive`), thrown away (`writeoff`, needs a note) or counted (`adjust` to an exact number). */
  moveStock: (
    kind: ShelfMove,
    body: { productId: string; variantId: string; qty: number; note?: string; unitCost?: number | null; supplier?: string; invoiceNo?: string }
  ) => request<StockRow>(`/admin/stock/${kind}`, { method: 'POST', body: JSON.stringify(body) }),
  /** Owner only: set a variant's average cost at this branch. */
  setCost: (body: { productId: string; variantId: string; unitCost: number; note?: string }) =>
    request<StockRow>('/admin/stock/cost', { method: 'POST', body: JSON.stringify(body) }),
  stockMoves: (params: PageParams & { productId?: string; reason?: string; from?: string; to?: string } = {}) =>
    request<Page<StockMove> & { canSeeCosts?: boolean }>(`/admin/stock/moves${qs({ ...params })}`),
  /** Managers and the owner (docs/shop-cost-and-reports.md). */
  turnover: (q: ReportQuery = {}) => request<TurnoverReport>(`/admin/shop/turnover${qs({ ...q })}`),
  turnoverCsvUrl: (q: ReportQuery = {}) => `/api/admin/shop/turnover${qs({ ...q, format: 'csv', branchId: getActiveBranch() ?? undefined })}`,
  shopStats: (q: ReportQuery = {}) => request<ShopStats>(`/admin/shop/stats${qs({ ...q })}`),
  stockMovesCsvUrl: (params: { productId?: string; reason?: string; from?: string; to?: string } = {}) => {
    const branch = getActiveBranch();
    return `/api/admin/stock/moves${qs({ ...params, format: 'csv', branchId: branch ?? undefined })}`;
  },
};
