import { createContext, useCallback, useContext, useEffect, useRef, useState, type ReactNode } from 'react';
import { api } from '../../lib/api';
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
  createOrder: (payload: { channel: string; customerName: string; customerPhone: string; note?: string; lines: { menuItemId: string; qty: number }[] }) => Promise<Order>;
  setOrderStatus: (id: string, status: OrderStatus) => Promise<void>;

  menu: MenuItem[];
  loadingMenu: boolean;
  refreshMenu: () => Promise<void>;

  customers: Customer[];
  loadingCustomers: boolean;
  refreshCustomers: () => Promise<void>;
  updateCustomer: (id: string, patch: { name?: string; phone?: string; email?: string }) => Promise<void>;
  adjustPoints: (id: string, delta: number) => Promise<void>;

  store: Store | null;
  refreshStore: () => Promise<void>;

  q: string;
  setQ: (q: string) => void;
}

const AdminContext = createContext<AdminContextValue | null>(null);

export function AdminProvider({ children }: { children: ReactNode }) {
  const [orders, setOrders] = useState<Order[]>([]);
  const [loadingOrders, setLoadingOrders] = useState(true);
  const [menu, setMenu] = useState<MenuItem[]>([]);
  const [loadingMenu, setLoadingMenu] = useState(true);
  const [customers, setCustomers] = useState<Customer[]>([]);
  const [loadingCustomers, setLoadingCustomers] = useState(true);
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

  // These fetch everything — they feed the live board, the KPI strip, the
  // counter-order picker and the customer grouping, all of which need the
  // whole set rather than a single page. The big tables page against the
  // server themselves through usePagedList.
  const refreshOrders = useCallback(async () => {
    setOrders(await api.allOrders());
  }, []);
  const refreshMenu = useCallback(async () => {
    setMenu(await api.allMenu());
  }, []);
  const refreshCustomers = useCallback(async () => {
    setCustomers(await api.allCustomers());
  }, []);
  const refreshStore = useCallback(async () => {
    setStore(await api.getStore());
  }, []);

  useEffect(() => {
    refreshOrders().finally(() => setLoadingOrders(false));
    refreshMenu().finally(() => setLoadingMenu(false));
    refreshCustomers().finally(() => setLoadingCustomers(false));
    refreshStore().catch(() => undefined);
  }, [refreshOrders, refreshMenu, refreshCustomers, refreshStore]);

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
      setOrders((prev) => (prev.some((o) => o.id === order.id) ? prev.map((o) => (o.id === order.id ? order : o)) : [order, ...prev]));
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
    async (payload: { channel: string; customerName: string; customerPhone: string; note?: string; lines: { menuItemId: string; qty: number }[] }) => {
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
        if (current) setOrders((prev) => prev.map((o) => (o.id === id ? current : o)));
      }
      throw err;
    }
    setOrders((prev) => prev.map((o) => (o.id === id ? updated : o)));
    // Completing a ticket credits loyalty points on the server.
    if (status === 'completed') await refreshCustomers().catch(() => undefined);
  }, [refreshCustomers]);

  const updateCustomer = useCallback(async (id: string, patch: { name?: string; phone?: string; email?: string }) => {
    const updated = await api.updateCustomer(id, patch);
    setCustomers((prev) => prev.map((c) => (c.id === id ? updated : c)));
  }, []);

  const adjustPoints = useCallback(async (id: string, delta: number) => {
    const updated = await api.adjustPoints(id, delta);
    setCustomers((prev) => prev.map((c) => (c.id === id ? updated : c)));
  }, []);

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
        customers,
        loadingCustomers,
        refreshCustomers,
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
