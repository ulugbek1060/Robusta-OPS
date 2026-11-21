import { createContext, useCallback, useContext, useEffect, useRef, useState, type ReactNode } from 'react';
import { api, type CustomerPatch, type NewOrderPayload } from '../../lib/api';
import { ApiError } from '../../lib/http';
import { playNewOrderChime } from '../../lib/chime';
import type { Order, OrderStatus } from '../../types/order';
import type { MenuItem } from '../../types/menuItem';
import type { Customer } from '../../types/customer';
import type { Store } from '../../types/store';

interface AdminContextValue {
  orders: Order[];
  loadingOrders: boolean;
  refreshOrders: () => Promise<void>;
  createOrder: (payload: NewOrderPayload) => Promise<Order>;
  setOrderStatus: (id: string, status: OrderStatus) => Promise<void>;

  menu: MenuItem[];
  loadingMenu: boolean;
  refreshMenu: () => Promise<void>;

  /** Both resolve to the saved row, so the screen showing it can update. */
  updateCustomer: (id: string, patch: CustomerPatch) => Promise<Customer>;
  adjustPoints: (id: string, delta: number, note: string) => Promise<Customer>;

  store: Store | null;
  refreshStore: () => Promise<void>;

  q: string;
  setQ: (q: string) => void;
}

const AdminContext = createContext<AdminContextValue | null>(null);

/** Swaps in the fresh copy of one row, leaving the list order alone. */
function replaceById<T extends { id: string }>(list: T[], row: T): T[] {
  return list.map((x) => (x.id === row.id ? row : x));
}

export function AdminProvider({ children }: { children: ReactNode }) {
  const [orders, setOrders] = useState<Order[]>([]);
  const [loadingOrders, setLoadingOrders] = useState(true);
  const [menu, setMenu] = useState<MenuItem[]>([]);
  const [loadingMenu, setLoadingMenu] = useState(true);
  const [store, setStore] = useState<Store | null>(null);
  const [q, setQ] = useState('');

  // Which ticket ids this screen already knows, so the stream can tell a new
  // ticket from an update without doing side effects inside setOrders.
  const knownIds = useRef(new Set<string>());
  useEffect(() => {
    knownIds.current = new Set(orders.map((o) => o.id));
  }, [orders]);
  // Counter orders this screen is placing right now. The stream can deliver
  // one before the POST returns; the barista who rang it up needs no chime.
  const creating = useRef(0);

  // Only the live slice of orders is kept here: every open ticket plus today's
  // (for the board, its KPI strip and the accept alert). History and customers
  // grow without bound, so those tables page against the server themselves
  // through usePagedList. The menu is a bounded list the counter picker needs whole.
  const refreshOrders = useCallback(async () => {
    const midnight = new Date();
    midnight.setHours(0, 0, 0, 0);
    setOrders(await api.liveOrders(midnight));
  }, []);
  const refreshMenu = useCallback(async () => {
    setMenu(await api.allMenu());
  }, []);
  const refreshStore = useCallback(async () => {
    setStore(await api.getStore());
  }, []);

  useEffect(() => {
    refreshOrders().finally(() => setLoadingOrders(false));
    refreshMenu().finally(() => setLoadingMenu(false));
    refreshStore().catch(() => undefined);
  }, [refreshOrders, refreshMenu, refreshStore]);

  // Tickets placed elsewhere — the mobile app, another till — arrive over this
  // stream. After a dropped connection the whole list is refetched, since any
  // events sent while it was down are gone.
  useEffect(() => {
    const source = api.orderStream();
    let dropped = false;
    source.addEventListener('order', (e) => {
      const order = JSON.parse((e as MessageEvent<string>).data) as Order;
      // Pending app orders ring through the accept alert's own alarm instead.
      if (order.status === 'new' && !knownIds.current.has(order.id) && creating.current === 0) playNewOrderChime();
      knownIds.current.add(order.id);
      setOrders((prev) => (prev.some((o) => o.id === order.id) ? replaceById(prev, order) : [order, ...prev]));
    });
    source.onerror = () => {
      dropped = true;
    };
    source.onopen = () => {
      if (dropped) refreshOrders().catch(() => undefined);
      dropped = false;
    };
    return () => source.close();
  }, [refreshOrders]);

  const createOrder = useCallback(
    async (payload: NewOrderPayload) => {
      creating.current += 1;
      try {
        const order = await api.createOrder(payload);
        // The stream may have delivered this ticket already.
        setOrders((prev) => [order, ...prev.filter((o) => o.id !== order.id)]);
        return order;
      } finally {
        creating.current -= 1;
      }
    },
    []
  );

  const setOrderStatus = useCallback(async (id: string, status: OrderStatus) => {
    let updated: Order;
    try {
      updated = await api.setOrderStatus(id, status);
    } catch (err) {
      // The ticket moved on without us (it timed out, or another screen got to
      // it first). Show what it is now; the caller still reports the error.
      if (err instanceof ApiError && err.code === 'ORDER_EXPIRED') {
        setOrders((prev) => prev.map((o) => (o.id === id ? { ...o, status: 'cancelled', cancelReason: 'timeout', acceptBy: undefined } : o)));
      } else if (err instanceof ApiError && err.code === 'ORDER_CHANGED') {
        const current = (err.body as { order?: Order | null } | undefined)?.order;
        if (current) setOrders((prev) => replaceById(prev, current));
      }
      throw err;
    }
    setOrders((prev) => replaceById(prev, updated));
  }, []);

  const updateCustomer = useCallback((id: string, patch: CustomerPatch) => api.updateCustomer(id, patch), []);
  const adjustPoints = useCallback((id: string, delta: number, note: string) => api.adjustPoints(id, delta, note), []);

  return (
    <AdminContext.Provider
      value={{
        orders,
        loadingOrders,
        refreshOrders,
        createOrder,
        setOrderStatus,
        menu,
        loadingMenu,
        refreshMenu,
        updateCustomer,
        adjustPoints,
        store,
        refreshStore,
        q,
        setQ,
      }}
    >
      {children}
    </AdminContext.Provider>
  );
}

export function useAdmin(): AdminContextValue {
  const ctx = useContext(AdminContext);
  if (!ctx) throw new Error('useAdmin must be used within AdminProvider');
  return ctx;
}
