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
  Package,
} from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { isActiveBranch } from '../../types/branch';
import AdminLiveOrders from './AdminLiveOrders';
import AdminOrderHistory from './AdminOrderHistory';
import AdminCustomers from './AdminCustomers';
import AdminMenu from './AdminMenu';
import AdminShelf from './AdminShelf';
import AdminAnalytics from './AdminAnalytics';
import AdminLoyalty from './AdminLoyalty';
import AdminSettings from './AdminSettings';
import CounterOrderDialog from './CounterOrderDialog';
import PendingOrdersAlert from './PendingOrdersAlert';
import { BrandMark } from '../../components/BrandMark';
import { LanguageSwitcher } from '../../components/LanguageSwitcher';
import { useT } from '../../i18n/I18nContext';
import type { MsgKey } from '../../i18n/en';

type Tab = 'live' | 'history' | 'customers' | 'menu' | 'shelf' | 'analytics' | 'loyalty' | 'settings';

const TABS: { key: Tab; Icon: ComponentType<{ style?: React.CSSProperties }> }[] = [
  { key: 'live', Icon: ListChecks },
  { key: 'history', Icon: ClockCounterClockwise },
  { key: 'customers', Icon: Users },
  { key: 'menu', Icon: ForkKnife },
  { key: 'shelf', Icon: Package },
  { key: 'analytics', Icon: ChartLine },
  { key: 'loyalty', Icon: Gift },
  { key: 'settings', Icon: SlidersHorizontal },
];

/** Each tab's nav label doubles as its page title. */
const PAGE_META: Record<Tab, { kicker: MsgKey; title: MsgKey; subtitle: MsgKey }> = {
  live: { kicker: 'page.live.kicker', title: 'nav.live', subtitle: 'page.live.subtitle' },
  history: { kicker: 'page.history.kicker', title: 'nav.history', subtitle: 'page.history.subtitle' },
  customers: { kicker: 'page.customers.kicker', title: 'nav.customers', subtitle: 'page.customers.subtitle' },
  menu: { kicker: 'page.menu.kicker', title: 'nav.menu', subtitle: 'page.menu.subtitle' },
  shelf: { kicker: 'page.shelf.kicker', title: 'nav.shelf', subtitle: 'page.shelf.subtitle' },
  analytics: { kicker: 'page.analytics.kicker', title: 'nav.analytics', subtitle: 'page.analytics.subtitle' },
  loyalty: { kicker: 'page.loyalty.kicker', title: 'nav.loyalty', subtitle: 'page.loyalty.subtitle' },
  settings: { kicker: 'page.settings.kicker', title: 'nav.settings', subtitle: 'page.settings.subtitle' },
};

export default function AdminLayout({ onLogout, onBackToOwner }: { onLogout: () => void; onBackToOwner?: () => void }) {
  const { t } = useT();
  const [tab, setTab] = useState<Tab>('live');
  const [counterOrderOpen, setCounterOrderOpen] = useState(false);
  const { orders, q, setQ, refreshOrders, store } = useAdmin();

  const newCount = orders.filter((o) => o.status === 'new').length;
  const meta = PAGE_META[tab];

  const goTab = (t: Tab) => {
    setTab(t);
    setQ('');
  };

  return (
    <div className="ad-shell">
      <aside className="ad-side">
        <div className="ad-side-brand">
          <BrandMark size={26} />
          <span style={{ fontFamily: 'var(--font-heading)', fontSize: 18, letterSpacing: '-0.02em' }}>Robusta</span>
          <span className="text-muted ad-hide-xs" style={{ fontSize: 11, letterSpacing: '0.1em', textTransform: 'uppercase' }}>
            {t('brand.ops')}
          </span>
        </div>

        <nav className="ad-side-nav">
          {TABS.map((item) => (
            <button key={item.key} onClick={() => goTab(item.key)} className={`ad-nav-btn${item.key === tab ? ' is-active' : ''}`}>
              <item.Icon style={{ fontSize: 16, flexShrink: 0 }} />
              {t(PAGE_META[item.key].title)}
              {item.key === 'live' && newCount > 0 && <span className="ad-nav-count is-accent">{newCount}</span>}
            </button>
          ))}
        </nav>

        <div className="ad-side-foot">
          <LanguageSwitcher />
          {/* Only the owner gets this — a worker has nowhere else to go. */}
          {onBackToOwner && (
            <button onClick={onBackToOwner} className="ad-nav-btn" style={{ color: 'var(--color-accent-400)' }}>
              <ArrowLeft style={{ flexShrink: 0 }} />
              <span className="ad-hide-xs">{t('admin.allBranches')}</span>
            </button>
          )}
          {/* Shared by both apps, so each app shell passes in its own logout. */}
          <button onClick={onLogout} className="ad-nav-btn">
            <SignOut style={{ flexShrink: 0 }} />
            <span className="ad-hide-xs">{t('common.logout')}</span>
          </button>
          {store && (
            <div className="ad-side-store">
              <div className="text-muted" style={{ fontSize: 10, letterSpacing: '0.08em', textTransform: 'uppercase', marginBottom: 4 }}>
                {t('admin.branch')}
              </div>
              <div style={{ fontFamily: 'var(--font-heading)', fontSize: 14 }}>{store.name}</div>
              <div className="text-muted">
                {store.isOpen ? t('common.isOpen') : t('common.isClosed')} · {t('admin.closesAt', { time: store.closesAt })}
              </div>
            </div>
          )}
        </div>
      </aside>

      <main className="ad-main">
        <header style={{ display: 'flex', gap: 14, alignItems: 'flex-end', flexWrap: 'wrap', marginBottom: 24 }}>
          <div>
            <div className="text-muted" style={{ fontSize: 12, letterSpacing: '0.09em', textTransform: 'uppercase', marginBottom: 5 }}>
              {t(meta.kicker)}
            </div>
            <h1 style={{ fontSize: 'clamp(22px, 4vw, 30px)', margin: 0, letterSpacing: '-0.025em' }}>{t(meta.title)}</h1>
            <div className="text-muted" style={{ fontSize: 13, marginTop: 4 }}>
              {t(meta.subtitle)}
            </div>
          </div>
          <div style={{ display: 'flex', gap: 8, marginLeft: 'auto', alignItems: 'center', flexWrap: 'wrap' }}>
            {/* The menu page has its own search, filters and status tabs. */}
            {tab !== 'menu' && tab !== 'shelf' && (
              <input className="input" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('admin.search')} style={{ width: 'auto', minWidth: 160, flex: '1 1 160px' }} />
            )}
            <button className="btn btn-secondary btn-icon" onClick={() => refreshOrders()} title={t('common.refresh')}>
              <ArrowsClockwise />
            </button>
            <button className="btn btn-primary" onClick={() => setCounterOrderOpen(true)} style={{ gap: 7, whiteSpace: 'nowrap' }}>
              {t('admin.counterOrder')}
            </button>
          </div>
        </header>

        {store && !isActiveBranch(store) && (
          <div
            role="status"
            style={{ marginBottom: 18, padding: '10px 14px', borderRadius: 'var(--radius-md)', background: 'var(--color-accent-100)', color: 'var(--color-accent-400)', fontSize: 13 }}
          >
            {t('admin.branchInactive')}
          </div>
        )}

        {tab === 'live' && <AdminLiveOrders onCounterOrder={() => setCounterOrderOpen(true)} />}
        {tab === 'history' && <AdminOrderHistory />}
        {tab === 'customers' && <AdminCustomers />}
        {tab === 'menu' && <AdminMenu />}
        {tab === 'shelf' && <AdminShelf />}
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
