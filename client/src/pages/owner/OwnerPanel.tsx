import { useState, type ComponentType } from 'react';
import { ChartPieSlice, Storefront, UsersThree, ForkKnife, SignOut, ArrowsClockwise } from '@phosphor-icons/react';
import { useOwner } from './OwnerContext';
import OwnerOverview from './OwnerOverview';
import OwnerBranches from './OwnerBranches';
import OwnerWorkers from './OwnerWorkers';
import OwnerMenu from './OwnerMenu';
import type { Branch } from '../../types/branch';

type Tab = 'overview' | 'branches' | 'menu' | 'workers';

const TABS: { key: Tab; label: string; Icon: ComponentType<{ style?: React.CSSProperties }> }[] = [
  { key: 'overview', label: 'Overview', Icon: ChartPieSlice },
  { key: 'branches', label: 'Branches', Icon: Storefront },
  { key: 'menu', label: 'Menu', Icon: ForkKnife },
  { key: 'workers', label: 'Workers', Icon: UsersThree },
];

const PAGE_META: Record<Tab, { kicker: string; title: string; subtitle: string }> = {
  overview: { kicker: 'Owner', title: 'All branches', subtitle: 'How every filial is trading, side by side' },
  branches: { kicker: 'Network', title: 'Branches', subtitle: 'Open a filial, edit its hours and location, or close it down' },
  menu: { kicker: 'Catalog', title: 'Menu', subtitle: 'One menu, served at every branch' },
  workers: { kicker: 'Staff', title: 'Workers', subtitle: 'Who works where, and what they sign in with' },
};

export default function OwnerPanel({ onLogout, onOpenBranch }: { onLogout: () => void; onOpenBranch: (b: Branch) => void }) {
  const [tab, setTab] = useState<Tab>('overview');
  const { refreshAll, branches, menu } = useOwner();
  const meta = PAGE_META[tab];

  const count = (key: Tab) => (key === 'branches' ? branches.length : key === 'menu' ? menu.filter((m) => !m.archived).length : 0);

  return (
    <div className="ad-shell">
      <aside className="ad-side">
        <div className="ad-side-brand">
          <div
            style={{
              width: 26,
              height: 26,
              borderRadius: 7,
              background: 'var(--color-brand-espresso)',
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
            Owner
          </span>
        </div>

        <nav className="ad-side-nav">
          {TABS.map((t) => {
            const n = count(t.key);
            return (
              <button key={t.key} onClick={() => setTab(t.key)} className={`ad-nav-btn${t.key === tab ? ' is-active' : ''}`}>
                <t.Icon style={{ fontSize: 16, flexShrink: 0 }} />
                {t.label}
                {n > 0 && <span className="ad-nav-count">{n}</span>}
              </button>
            );
          })}
        </nav>

        <div className="ad-side-foot">
          <button onClick={onLogout} className="ad-nav-btn">
            <SignOut style={{ flexShrink: 0 }} />
            <span className="ad-hide-xs">Log out</span>
          </button>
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
          <div style={{ display: 'flex', gap: 8, marginLeft: 'auto', alignItems: 'center' }}>
            <button className="btn btn-secondary btn-icon" onClick={() => refreshAll()} title="Refresh">
              <ArrowsClockwise />
            </button>
          </div>
        </header>

        {tab === 'overview' && <OwnerOverview onOpenBranch={onOpenBranch} />}
        {tab === 'branches' && <OwnerBranches onOpenBranch={onOpenBranch} />}
        {tab === 'menu' && <OwnerMenu />}
        {tab === 'workers' && <OwnerWorkers />}
      </main>
    </div>
  );
}
