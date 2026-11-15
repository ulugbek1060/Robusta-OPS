import { ArrowRight } from '@phosphor-icons/react';
import { useOwner } from './OwnerContext';
import { sum, shortSum } from '../../lib/format';
import type { Branch } from '../../types/branch';
import { useT } from '../../i18n/I18nContext';
import { intlLocale } from '../../i18n/lang';
import { useState } from 'react';
import { TopSellers } from '../../components/TopSellers';

function Kpi({ label, value, hint }: { label: string; value: string; hint?: string }) {
  return (
    <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 18, boxShadow: 'var(--shadow-sm)' }}>
      <div className="text-muted" style={{ fontSize: 11, letterSpacing: '0.08em', textTransform: 'uppercase', marginBottom: 8 }}>
        {label}
      </div>
      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 26, letterSpacing: '-0.02em' }}>{value}</div>
      {hint && (
        <div className="text-muted" style={{ fontSize: 12, marginTop: 4 }}>
          {hint}
        </div>
      )}
    </div>
  );
}

export default function OwnerOverview({ onOpenBranch }: { onOpenBranch: (b: Branch) => void }) {
  const { overview, loading } = useOwner();
  const { t, lang } = useT();

  if (loading && !overview) {
    return (
      <div className="text-muted" style={{ padding: '40px 0', textAlign: 'center' }}>
        {t('common.loading')}
      </div>
    );
  }
  if (!overview || overview.branches.length === 0) {
    return (
      <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 32, boxShadow: 'var(--shadow-sm)', textAlign: 'center' }}>
        <h3 style={{ fontSize: 18, margin: '0 0 6px' }}>{t('overview.noBranches')}</h3>
        <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
          {t('overview.addFirst')}
        </p>
      </div>
    );
  }

  const { totals, branches, days } = overview;
  const period = t('common.days', { n: days });

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 20 }}>
      <div className="ad-kpi">
        <Kpi label={t('nav.branches')} value={String(totals.branches)} hint={t('overview.activeFilials')} />
        <Kpi
          label={t('overview.revenue', { days: period })}
          value={sum(totals.revenue30d)}
          hint={t('overview.completedHint', { n: totals.orders30d.toLocaleString(intlLocale(lang)) })}
        />
        <Kpi label={t('overview.openTickets')} value={String(totals.openTickets)} hint={t('overview.openHint')} />
        <Kpi label={t('nav.workers')} value={String(totals.workers)} hint={t('overview.workersHint')} />
      </div>

      <OverviewTopSellers branches={overview.branches.map((r) => r.branch)} />

      <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)', padding: 4 }}>
        <div className="ad-scroll">
          <table className="table">
            <thead>
              <tr>
                <th>{t('col.branch')}</th>
                <th>{t('col.status')}</th>
                <th style={{ textAlign: 'right' }}>{t('overview.revenue', { days: period })}</th>
                <th style={{ textAlign: 'right' }}>{t('col.tickets')}</th>
                <th style={{ textAlign: 'right' }}>{t('col.open')}</th>
                <th style={{ textAlign: 'right' }}>{t('col.staff')}</th>
                <th style={{ textAlign: 'right' }}>{t('col.menu')}</th>
                <th style={{ textAlign: 'right' }}>{t('col.customers')}</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {branches.map((row) => (
                <tr key={row.branch.id}>
                  <td>
                    <div style={{ fontFamily: 'var(--font-heading)' }}>{row.branch.name}</div>
                    <div className="text-muted" style={{ fontSize: 12 }}>
                      {row.branch.address || '—'}
                    </div>
                  </td>
                  <td>
                    <span className={`tag ${row.branch.isOpen ? 'tag-teal' : 'tag-neutral'}`}>{row.branch.isOpen ? t('common.isOpen') : t('common.isClosed')}</span>
                  </td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{shortSum(row.revenue30d)}</td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{row.orders30d}</td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{row.openTickets}</td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{row.workers}</td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{row.menuItems}</td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{row.customers}</td>
                  <td style={{ textAlign: 'right' }}>
                    <button className="btn btn-ghost" onClick={() => onOpenBranch(row.branch)} style={{ gap: 5, whiteSpace: 'nowrap' }}>
                      {t('common.open')} <ArrowRight />
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}

/** Top sellers across the chain, or at the branch picked beside the title. */
function OverviewTopSellers({ branches }: { branches: Branch[] }) {
  const { t } = useT();
  const [branchId, setBranchId] = useState('');
  return (
    <TopSellers
      branchId={branchId || undefined}
      action={
        branches.length > 1 && (
          <select className="input" value={branchId} onChange={(e) => setBranchId(e.target.value)} style={{ width: 'auto' }} aria-label={t('top.where')}>
            <option value="">{t('top.allBranches')}</option>
            {branches.map((b) => (
              <option key={b.id} value={b.id}>
                {b.name}
              </option>
            ))}
          </select>
        )
      }
    />
  );
}
