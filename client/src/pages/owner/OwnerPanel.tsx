import { useState } from 'react';
import { ChartPieSlice, Storefront, UsersThree, ForkKnife, SignOut, ArrowsClockwise, Package, Gift, AddressBook, Images } from '@phosphor-icons/react';
import { useOwner } from './OwnerContext';
import OwnerOverview from './OwnerOverview';
import OwnerBranches from './OwnerBranches';
import OwnerWorkers from './OwnerWorkers';
import OwnerMenu from './OwnerMenu';
import OwnerShop from './OwnerShop';
import OwnerLoyalty from './OwnerLoyalty';
import OwnerAppUsers from './OwnerAppUsers';
import OwnerBanners from './OwnerBanners';
import type { Branch } from '../../types/branch';
import { AppShell, type ShellTab } from '../../components/AppShell';
import { useT } from '../../i18n/I18nContext';
import type { MsgKey } from '../../i18n/en';

type Tab = 'overview' | 'branches' | 'menu' | 'shop' | 'loyalty' | 'banners' | 'users' | 'workers';

const TABS: { key: Tab; label: MsgKey; Icon: ShellTab<Tab>['Icon'] }[] = [
  { key: 'overview', label: 'nav.overview', Icon: ChartPieSlice },
  { key: 'branches', label: 'nav.branches', Icon: Storefront },
  { key: 'menu', label: 'nav.menu', Icon: ForkKnife },
  { key: 'shop', label: 'nav.shop', Icon: Package },
  { key: 'loyalty', label: 'nav.loyalty', Icon: Gift },
  { key: 'banners', label: 'nav.banners', Icon: Images },
  { key: 'users', label: 'nav.users', Icon: AddressBook },
  { key: 'workers', label: 'nav.workers', Icon: UsersThree },
];

const PAGE_META: Record<Tab, { kicker: MsgKey; title: MsgKey; subtitle: MsgKey }> = {
  overview: { kicker: 'page.overview.kicker', title: 'page.overview.title', subtitle: 'page.overview.subtitle' },
  branches: { kicker: 'page.branches.kicker', title: 'nav.branches', subtitle: 'page.branches.subtitle' },
  menu: { kicker: 'page.menu.kicker', title: 'nav.menu', subtitle: 'page.ownerMenu.subtitle' },
  shop: { kicker: 'page.shop.kicker', title: 'nav.shop', subtitle: 'page.shop.subtitle' },
  loyalty: { kicker: 'page.loyalty.kicker', title: 'nav.loyalty', subtitle: 'page.loyalty.subtitle' },
  banners: { kicker: 'page.banners.kicker', title: 'nav.banners', subtitle: 'page.banners.subtitle' },
  users: { kicker: 'page.users.kicker', title: 'nav.users', subtitle: 'page.users.subtitle' },
  workers: { kicker: 'page.workers.kicker', title: 'nav.workers', subtitle: 'page.workers.subtitle' },
};

export default function OwnerPanel({ onLogout, onOpenBranch }: { onLogout: () => void; onOpenBranch: (b: Branch) => void }) {
  const { t } = useT();
  const [tab, setTab] = useState<Tab>('overview');
  const { refreshAll, branches, menu } = useOwner();
  const meta = PAGE_META[tab];

  const count = (key: Tab) => (key === 'branches' ? branches.length : key === 'menu' ? menu.filter((m) => !m.archived).length : 0);

  return (
    <AppShell
      badge={t('brand.owner')}
      tabs={TABS.map((item) => ({ key: item.key, label: t(item.label), Icon: item.Icon, count: count(item.key) }))}
      active={tab}
      onSelect={setTab}
      footer={
        <button onClick={onLogout} className="shell-link" title={t('common.logout')}>
          <SignOut className="shell-link-icon" />
          <span className="shell-link-label">{t('common.logout')}</span>
        </button>
      }
      header={{
        kicker: t(meta.kicker),
        title: t(meta.title),
        subtitle: t(meta.subtitle),
        actions: (
          <button className="btn btn-secondary btn-icon" onClick={() => refreshAll()} title={t('common.refresh')} aria-label={t('common.refresh')}>
            <ArrowsClockwise />
          </button>
        ),
      }}
    >
      {tab === 'overview' && <OwnerOverview onOpenBranch={onOpenBranch} />}
      {tab === 'branches' && <OwnerBranches onOpenBranch={onOpenBranch} />}
      {tab === 'menu' && <OwnerMenu />}
      {tab === 'shop' && <OwnerShop />}
      {tab === 'loyalty' && <OwnerLoyalty />}
      {tab === 'banners' && <OwnerBanners />}
      {tab === 'users' && <OwnerAppUsers />}
      {tab === 'workers' && <OwnerWorkers />}
    </AppShell>
  );
}
