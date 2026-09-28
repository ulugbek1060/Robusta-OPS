import { useState, type ComponentType } from 'react';
import {
  ListChecks,
  ClockCounterClockwise,
  Users,
  ForkKnife,
  ChartLine,
  Gift,
  SlidersHorizontal,
  ArrowsClockwise,
  ArrowLeft,
  SignOut,
} from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import AdminLiveOrders from './AdminLiveOrders';
import AdminOrderHistory from './AdminOrderHistory';
import AdminCustomers from './AdminCustomers';
import AdminMenu from './AdminMenu';
import AdminAnalytics from './AdminAnalytics';
import AdminLoyalty from './AdminLoyalty';
import AdminSettings from './AdminSettings';
import CounterOrderDialog from './CounterOrderDialog';
import PendingOrdersAlert from './PendingOrdersAlert';

type Tab = 'live' | 'history' | 'customers' | 'menu' | 'analytics' | 'loyalty' | 'settings';

const TABS: { key: Tab; label: string; Icon: ComponentType<{ style?: React.CSSProperties }> }[] = [
  { key: 'live', label: 'Live orders', Icon: ListChecks },
  { key: 'history', label: 'Order history', Icon: ClockCounterClockwise },
  { key: 'customers', label: 'Customers', Icon: Users },
  { key: 'menu', label: 'Menu', Icon: ForkKnife },
  { key: 'analytics', label: 'Analytics', Icon: ChartLine },
  { key: 'loyalty', label: 'Loyalty', Icon: Gift },
  { key: 'settings', label: 'Settings', Icon: SlidersHorizontal },
];

const PAGE_META: Record<Tab, { kicker: string; title: string; subtitle: string }> = {
  live: { kicker: 'Queue', title: 'Live orders', subtitle: 'Tickets for the floor — updates as they land' },
  history: { kicker: 'Records', title: 'Order history', subtitle: 'Every ticket ever placed, searchable' },
  customers: { kicker: 'CRM', title: 'Customers', subtitle: 'Everyone who has ordered, with their loyalty balance' },
  menu: { kicker: 'Catalog', title: 'Menu', subtitle: 'The chain-wide menu this branch serves' },
  analytics: { kicker: 'Dashboard', title: 'Analytics', subtitle: 'Revenue, top sellers and channel mix' },
  loyalty: { kicker: 'Rewards', title: 'Loyalty', subtitle: 'Points issued and who is close to a reward' },
  settings: { kicker: 'Store', title: 'Settings', subtitle: 'Hours, address and store status' },
};

export default function AdminLayout({ onLogout, onBackToOwner }: { onLogout: () => void; onBackToOwner?: () => void }) {
  const [tab, setTab] = useState<Tab>('live');
  const [counterOrderOpen, setCounterOrderOpen] = useState(false);
  const { orders, q, setQ, refreshOrders, store } = useAdmin();

  const newCount = orders.filter((o) => o.status === 'new').length;
  const meta = PAGE_META[tab];

  const goTab = (t: Tab) => {
    setTab(t);
    setQ('');
  };

  // This screen is shared by both apps, so it does not know which sign-in it
  // is ending — each app shell calls its own logout endpoint.
  const logout = () => onLogout();

  return (
    <div className="ad-shell">
      <aside className="ad-side">
        <div className="ad-side-brand">
          <div
            style={{
              width: 26,
              height: 26,
              borderRadius: 7,
              background: 'var(--color-accent)',
              display: 'grid',
              placeItems: 'center',
              color: '#fff',
              fontFamily: 'var(--font-heading)',
              fontSize: 13,
              flexShrink: 0,
            }}
          >
            R
          </div>
          <span style={{ fontFamily: 'var(--font-heading)', fontSize: 18, letterSpacing: '-0.02em' }}>Robusta</span>
          <span className="text-muted ad-hide-xs" style={{ fontSize: 11, letterSpacing: '0.1em', textTransform: 'uppercase' }}>
            Ops
          </span>
        </div>

        <nav className="ad-side-nav">
          {TABS.map((t) => (
            <button key={t.key} onClick={() => goTab(t.key)} className={`ad-nav-btn${t.key === tab ? ' is-active' : ''}`}>
              <t.Icon style={{ fontSize: 16, flexShrink: 0 }} />
              {t.label}
              {t.key === 'live' && newCount > 0 && <span className="ad-nav-count is-accent">{newCount}</span>}
            </button>
          ))}
        </nav>

        <div className="ad-side-foot">
          {/* Only the owner gets this — a worker has nowhere else to go. */}
          {onBackToOwner && (
            <button onClick={onBackToOwner} className="ad-nav-btn" style={{ color: 'var(--color-accent-400)' }}>
              <ArrowLeft style={{ flexShrink: 0 }} />
              <span className="ad-hide-xs">All branches</span>
            </button>
          )}
          <button onClick={logout} className="ad-nav-btn">
            <SignOut style={{ flexShrink: 0 }} />
            <span className="ad-hide-xs">Log out</span>
          </button>
          {store && (
            <div className="ad-side-store">
              <div className="text-muted" style={{ fontSize: 10, letterSpacing: '0.08em', textTransform: 'uppercase', marginBottom: 4 }}>
                Branch
              </div>
              <div style={{ fontFamily: 'var(--font-heading)', fontSize: 14 }}>{store.name}</div>
              <div className="text-muted">
                {store.isOpen ? 'Open' : 'Closed'} · closes {store.closesAt}
              </div>
            </div>
          )}
        </div>
      </aside>

      <main className="ad-main">
        <header style={{ display: 'flex', gap: 14, alignItems: 'flex-end', flexWrap: 'wrap', marginBottom: 24 }}>
          <div>
            <div className="text-muted" style={{ fontSize: 12, letterSpacing: '0.09em', textTransform: 'uppercase', marginBottom: 5 }}>
              {meta.kicker}
            </div>
            <h1 style={{ fontSize: 'clamp(22px, 4vw, 30px)', margin: 0, letterSpacing: '-0.025em' }}>{meta.title}</h1>
            <div className="text-muted" style={{ fontSize: 13, marginTop: 4 }}>
              {meta.subtitle}
            </div>
          </div>
          <div style={{ display: 'flex', gap: 8, marginLeft: 'auto', alignItems: 'center', flexWrap: 'wrap' }}>
            <input className="input" value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search orders or customers" style={{ width: 'auto', minWidth: 160, flex: '1 1 160px' }} />
            <button className="btn btn-secondary btn-icon" onClick={() => refreshOrders()} title="Refresh">
              <ArrowsClockwise />
            </button>
            <button className="btn btn-primary" onClick={() => setCounterOrderOpen(true)} style={{ gap: 7, whiteSpace: 'nowrap' }}>
              Counter order
            </button>
          </div>
        </header>

        {tab === 'live' && <AdminLiveOrders onCounterOrder={() => setCounterOrderOpen(true)} />}
        {tab === 'history' && <AdminOrderHistory />}
        {tab === 'customers' && <AdminCustomers />}
        {tab === 'menu' && <AdminMenu />}
        {tab === 'analytics' && <AdminAnalytics />}
        {tab === 'loyalty' && <AdminLoyalty />}
        {tab === 'settings' && <AdminSettings />}
      </main>

      {counterOrderOpen && <CounterOrderDialog onClose={() => setCounterOrderOpen(false)} />}
      {/* On every tab, not just Live orders, so a waiting app order is never missed. */}
      <PendingOrdersAlert />
    </div>
  );
}
