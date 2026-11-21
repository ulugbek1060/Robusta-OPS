import { useState } from 'react';
import {
  ListChecks,
  ClockCounterClockwise,
  Users,
  ForkKnife,
  ChartLine,
  SlidersHorizontal,
  ArrowsClockwise,
  ArrowLeft,
  SignOut,
  Package,
  Plus,
  MagnifyingGlass,
} from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { isActiveBranch } from '../../types/branch';
import AdminLiveOrders from './AdminLiveOrders';
import AdminOrderHistory from './AdminOrderHistory';
import AdminCustomers from './AdminCustomers';
import AdminMenu from './AdminMenu';
import AdminShelf from './AdminShelf';
import AdminAnalytics from './AdminAnalytics';
import AdminSettings from './AdminSettings';
import CounterOrderDialog from './CounterOrderDialog';
import PendingOrdersAlert from './PendingOrdersAlert';
import { AppShell, type ShellTab } from '../../components/AppShell';
import { useT } from '../../i18n/I18nContext';
import type { MsgKey } from '../../i18n/en';

type Tab = 'live' | 'history' | 'customers' | 'menu' | 'shelf' | 'analytics' | 'settings';

const TABS: { key: Tab; Icon: ShellTab<Tab>['Icon'] }[] = [
  { key: 'live', Icon: ListChecks },
  { key: 'history', Icon: ClockCounterClockwise },
  { key: 'customers', Icon: Users },
  { key: 'menu', Icon: ForkKnife },
  { key: 'shelf', Icon: Package },
  { key: 'analytics', Icon: ChartLine },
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

  const actions = (
    <>
      {/* The menu page has its own search, filters and status tabs. */}
      {tab !== 'menu' && tab !== 'shelf' && (
        <div className="search-field page-search">
          <MagnifyingGlass aria-hidden />
          <input className="input" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('admin.search')} />
        </div>
      )}
      <button className="btn btn-secondary btn-icon" onClick={() => refreshOrders()} title={t('common.refresh')} aria-label={t('common.refresh')}>
        <ArrowsClockwise />
      </button>
      <button className="btn btn-primary" onClick={() => setCounterOrderOpen(true)}>
        <Plus weight="bold" />
        {t('admin.counterOrder')}
      </button>
    </>
  );

  const footer = (
    <>
      {store && (
        <div className="shell-store">
          <span className={`shell-store-dot${store.isOpen ? ' is-open' : ''}`} aria-hidden />
          <div className="min-w-0">
            <div className="shell-store-name">{store.name}</div>
            <div className="shell-store-meta">
              {store.isOpen ? t('common.isOpen') : t('common.isClosed')} · {t('admin.closesAt', { time: store.closesAt })}
            </div>
          </div>
        </div>
      )}
      {/* Only the owner gets this — a worker has nowhere else to go. */}
      {onBackToOwner && (
        <button onClick={onBackToOwner} className="shell-link" title={t('admin.allBranches')}>
          <ArrowLeft className="shell-link-icon" />
          <span className="shell-link-label">{t('admin.allBranches')}</span>
        </button>
      )}
      {/* Shared by both apps, so each app shell passes in its own logout. */}
      <button onClick={onLogout} className="shell-link" title={t('common.logout')}>
        <SignOut className="shell-link-icon" />
        <span className="shell-link-label">{t('common.logout')}</span>
      </button>
    </>
  );

  return (
    <>
      <AppShell
        badge={t('brand.ops')}
        tabs={TABS.map((item) => ({
          key: item.key,
          label: t(PAGE_META[item.key].title),
          Icon: item.Icon,
          count: item.key === 'live' ? newCount : 0,
          urgent: true,
        }))}
        active={tab}
        onSelect={goTab}
        footer={footer}
        header={{ kicker: t(meta.kicker), title: t(meta.title), subtitle: t(meta.subtitle), actions }}
      >
        {store && !isActiveBranch(store) && (
          <div role="status" className="notice">
            {t('admin.branchInactive')}
          </div>
        )}

        {tab === 'live' && <AdminLiveOrders onCounterOrder={() => setCounterOrderOpen(true)} />}
        {tab === 'history' && <AdminOrderHistory />}
        {tab === 'customers' && <AdminCustomers />}
        {tab === 'menu' && <AdminMenu />}
        {tab === 'shelf' && <AdminShelf />}
        {tab === 'analytics' && <AdminAnalytics />}
        {tab === 'settings' && <AdminSettings />}
      </AppShell>

      {counterOrderOpen && <CounterOrderDialog onClose={() => setCounterOrderOpen(false)} />}
      {/* On every tab, not just Live orders, so a waiting app order is never missed. */}
      <PendingOrdersAlert />
    </>
  );
}
