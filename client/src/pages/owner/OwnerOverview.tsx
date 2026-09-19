import { ArrowRight } from '@phosphor-icons/react';
import { useOwner } from './OwnerContext';
import { usd, shortUsd } from '../../lib/format';
import type { Branch } from '../../types/branch';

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

  if (loading && !overview) {
    return (
      <div className="text-muted" style={{ padding: '40px 0', textAlign: 'center' }}>
        Loading…
      </div>
    );
  }
  if (!overview || overview.branches.length === 0) {
    return (
      <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 32, boxShadow: 'var(--shadow-sm)', textAlign: 'center' }}>
        <h3 style={{ fontSize: 18, margin: '0 0 6px' }}>No branches yet</h3>
        <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
          Add your first filial from the Branches tab.
        </p>
      </div>
    );
  }

  const { totals, branches, days } = overview;

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 20 }}>
      <div className="ad-kpi">
        <Kpi label="Branches" value={String(totals.branches)} hint="Active filials" />
        <Kpi label={`Revenue · ${days}d`} value={usd(totals.revenue30d)} hint={`${totals.orders30d.toLocaleString('en-US')} tickets completed`} />
        <Kpi label="Open tickets" value={String(totals.openTickets)} hint="Across every branch right now" />
        <Kpi label="Workers" value={String(totals.workers)} hint="Active staff accounts" />
      </div>

      <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)', padding: 4 }}>
        <div className="ad-scroll">
          <table className="table">
            <thead>
              <tr>
                <th>Branch</th>
                <th>Status</th>
                <th style={{ textAlign: 'right' }}>Revenue · {days}d</th>
                <th style={{ textAlign: 'right' }}>Tickets</th>
                <th style={{ textAlign: 'right' }}>Open</th>
                <th style={{ textAlign: 'right' }}>Staff</th>
                <th style={{ textAlign: 'right' }}>Menu</th>
                <th style={{ textAlign: 'right' }}>Customers</th>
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
                    <span className={`tag ${row.branch.isOpen ? 'tag-teal' : 'tag-neutral'}`}>{row.branch.isOpen ? 'Open' : 'Closed'}</span>
                  </td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{shortUsd(row.revenue30d)}</td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{row.orders30d}</td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{row.openTickets}</td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{row.workers}</td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{row.menuItems}</td>
                  <td style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>{row.customers}</td>
                  <td style={{ textAlign: 'right' }}>
                    <button className="btn btn-ghost" onClick={() => onOpenBranch(row.branch)} style={{ gap: 5, whiteSpace: 'nowrap' }}>
                      Open <ArrowRight />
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
