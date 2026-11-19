import { useState, type ComponentType } from 'react';
import { ChartPieSlice, Storefront, UsersThree, ForkKnife, SignOut, ArrowsClockwise, Package, Gift, AddressBook } from '@phosphor-icons/react';
import { useOwner } from './OwnerContext';
import OwnerOverview from './OwnerOverview';
import OwnerBranches from './OwnerBranches';
import OwnerWorkers from './OwnerWorkers';
import OwnerMenu from './OwnerMenu';
import OwnerShop from './OwnerShop';
import OwnerLoyalty from './OwnerLoyalty';
import OwnerAppUsers from './OwnerAppUsers';
import type { Branch } from '../../types/branch';
import { useTopNav } from '../../components/useTopNav';
import { BrandMark } from '../../components/BrandMark';
import { LanguageSwitcher } from '../../components/LanguageSwitcher';
import { useT } from '../../i18n/I18nContext';
import type { MsgKey } from '../../i18n/en';

type Tab = 'overview' | 'branches' | 'menu' | 'shop' | 'loyalty' | 'users' | 'workers';

const TABS: { key: Tab; label: MsgKey; Icon: ComponentType<{ style?: React.CSSProperties }> }[] = [
  { key: 'overview', label: 'nav.overview', Icon: ChartPieSlice },
  { key: 'branches', label: 'nav.branches', Icon: Storefront },
  { key: 'menu', label: 'nav.menu', Icon: ForkKnife },
  { key: 'shop', label: 'nav.shop', Icon: Package },
  { key: 'loyalty', label: 'nav.loyalty', Icon: Gift },
  { key: 'users', label: 'nav.users', Icon: AddressBook },
  { key: 'workers', label: 'nav.workers', Icon: UsersThree },
];

const PAGE_META: Record<Tab, { kicker: MsgKey; title: MsgKey; subtitle: MsgKey }> = {
  overview: { kicker: 'page.overview.kicker', title: 'page.overview.title', subtitle: 'page.overview.subtitle' },
  branches: { kicker: 'page.branches.kicker', title: 'nav.branches', subtitle: 'page.branches.subtitle' },
  menu: { kicker: 'page.menu.kicker', title: 'nav.menu', subtitle: 'page.ownerMenu.subtitle' },
  shop: { kicker: 'page.shop.kicker', title: 'nav.shop', subtitle: 'page.shop.subtitle' },
  loyalty: { kicker: 'page.loyalty.kicker', title: 'nav.loyalty', subtitle: 'page.loyalty.subtitle' },
  users: { kicker: 'page.users.kicker', title: 'nav.users', subtitle: 'page.users.subtitle' },
  workers: { kicker: 'page.workers.kicker', title: 'nav.workers', subtitle: 'page.workers.subtitle' },
};

export default function OwnerPanel({ onLogout, onOpenBranch }: { onLogout: () => void; onOpenBranch: (b: Branch) => void }) {
  const { t } = useT();
  const [tab, setTab] = useState<Tab>('overview');
  const navRef = useTopNav(tab);
  const { refreshAll, branches, menu } = useOwner();
  const meta = PAGE_META[tab];

  const count = (key: Tab) => (key === 'branches' ? branches.length : key === 'menu' ? menu.filter((m) => !m.archived).length : 0);

  return (
    <div className="ad-shell">
      <aside className="ad-side">
        <div className="ad-side-brand">
          <BrandMark size={26} />
          <span style={{ fontFamily: 'var(--font-heading)', fontSize: 18, letterSpacing: '-0.02em' }}>Robusta</span>
          <span className="text-muted ad-hide-xs" style={{ fontSize: 11, letterSpacing: '0.1em', textTransform: 'uppercase' }}>
            {t('brand.owner')}
          </span>
        </div>

        <nav className="ad-side-nav" ref={navRef}>
          {TABS.map((item) => {
            const n = count(item.key);
            return (
              <button key={item.key} onClick={() => setTab(item.key)} className={`ad-nav-btn${item.key === tab ? ' is-active' : ''}`}>
                <item.Icon style={{ fontSize: 16, flexShrink: 0 }} />
                {t(item.label)}
                {n > 0 && <span className="ad-nav-count">{n}</span>}
              </button>
            );
          })}
        </nav>

        <div className="ad-side-foot">
          <LanguageSwitcher />
          <button onClick={onLogout} className="ad-nav-btn">
            <SignOut style={{ flexShrink: 0 }} />
            <span className="ad-hide-xs">{t('common.logout')}</span>
          </button>
        </div>
      </aside>

      <main className="ad-main">
        <header style={{ display: 'flex', gap: 14, alignItems: 'flex-end', flexWrap: 'wrap', marginBottom: 24 }}>
          <div>
            <div className="text-muted fs-12" style={{ letterSpacing: '0.09em', textTransform: 'uppercase', marginBottom: 5 }}>
              {t(meta.kicker)}
            </div>
            <h1 style={{ fontSize: 'clamp(22px, 4vw, 30px)', margin: 0, letterSpacing: '-0.025em' }}>{t(meta.title)}</h1>
            <div className="text-muted fs-13" style={{ marginTop: 4 }}>
              {t(meta.subtitle)}
            </div>
          </div>
          <div className="ml-auto" style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
            <button className="btn btn-secondary btn-icon" onClick={() => refreshAll()} title={t('common.refresh')}>
              <ArrowsClockwise />
            </button>
          </div>
        </header>

        {tab === 'overview' && <OwnerOverview onOpenBranch={onOpenBranch} />}
        {tab === 'branches' && <OwnerBranches onOpenBranch={onOpenBranch} />}
        {tab === 'menu' && <OwnerMenu />}
        {tab === 'shop' && <OwnerShop />}
        {tab === 'loyalty' && <OwnerLoyalty />}
        {tab === 'users' && <OwnerAppUsers />}
        {tab === 'workers' && <OwnerWorkers />}
      </main>
    </div>
  );
}
