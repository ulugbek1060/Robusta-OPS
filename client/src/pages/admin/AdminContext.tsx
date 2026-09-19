import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from 'react';
import { api } from '../../lib/api';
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

  const createOrder = useCallback(
    async (payload: { channel: string; customerName: string; customerPhone: string; note?: string; lines: { menuItemId: string; qty: number }[] }) => {
      const order = await api.createOrder(payload);
      setOrders((prev) => [order, ...prev]);
      return order;
    },
    []
  );

  const setOrderStatus = useCallback(async (id: string, status: OrderStatus) => {
    const updated = await api.setOrderStatus(id, status);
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
