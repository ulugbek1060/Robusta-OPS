import { useState } from 'react';
import { useAdmin } from './AdminContext';
import CustomerDetailPanel from './CustomerDetailPanel';

const TIERS = [
  { name: 'Regular', from: 0, perk: 'Earns 1 point per $1 spent' },
  { name: 'Silver', from: 100, perk: 'A free pastry every 10th visit' },
  { name: 'Gold', from: 300, perk: 'One free drink a month, priority queue' },
];

export default function AdminLoyalty() {
  const { customers } = useAdmin();
  const [selectedId, setSelectedId] = useState<string | null>(null);

  const ranked = [...customers].sort((a, b) => b.loyaltyPoints - a.loyaltyPoints);
  const totalPoints = customers.reduce((a, c) => a + c.loyaltyPoints, 0);
  const selected = ranked.find((c) => c.id === selectedId) || null;

  const tierFor = (points: number) => TIERS.slice().reverse().find((t) => points >= t.from) || TIERS[0];

  return (
    <div style={{ display: 'flex', gap: 16, alignItems: 'flex-start' }}>
      <div style={{ flex: 1, minWidth: 0 }}>
        <div className="ad-kpi" style={{ marginBottom: 16 }}>
          <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: '18px 20px', boxShadow: 'var(--shadow-sm)' }}>
            <div className="text-muted" style={{ fontSize: 12 }}>
              Points outstanding
            </div>
            <div style={{ fontFamily: 'var(--font-heading)', fontSize: 26, margin: '6px 0 2px' }}>{totalPoints.toLocaleString('en-US')}</div>
          </div>
          <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: '18px 20px', boxShadow: 'var(--shadow-sm)' }}>
            <div className="text-muted" style={{ fontSize: 12 }}>
              Enrolled customers
            </div>
            <div style={{ fontFamily: 'var(--font-heading)', fontSize: 26, margin: '6px 0 2px' }}>{customers.length}</div>
          </div>
        </div>

        <div style={{ display: 'flex', gap: 12, marginBottom: 16, flexWrap: 'wrap' }}>
          {TIERS.map((t) => (
            <div key={t.name} style={{ flex: '1 1 200px', background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 16, boxShadow: 'var(--shadow-sm)' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 6 }}>
                <span style={{ fontFamily: 'var(--font-heading)', fontSize: 14 }}>{t.name}</span>
                <span className="tag tag-teal">{t.from}+ pts</span>
              </div>
              <div className="text-muted" style={{ fontSize: 12 }}>
                {t.perk}
              </div>
            </div>
          ))}
        </div>

        <div className="ad-scroll" style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)', padding: '4px 16px 12px' }}>
          <table className="table" style={{ minWidth: 560 }}>
            <thead>
              <tr>
                <th>Customer</th>
                <th>Tier</th>
                <th>Points</th>
              </tr>
            </thead>
            <tbody>
              {ranked.map((c) => {
                const tier = tierFor(c.loyaltyPoints);
                return (
                  <tr key={c.id} onClick={() => setSelectedId(c.id)} style={{ cursor: 'pointer', background: c.id === selectedId ? 'color-mix(in srgb, var(--color-accent) 6%, transparent)' : undefined }}>
                    <td style={{ fontSize: 14, fontFamily: 'var(--font-heading)' }}>{c.name}</td>
                    <td>
                      <span className="tag tag-neutral">{tier.name}</span>
                    </td>
                    <td style={{ fontSize: 14 }}>{c.loyaltyPoints}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
          {ranked.length === 0 && (
            <div className="text-muted" style={{ padding: 40, textAlign: 'center', fontSize: 14 }}>
              No enrolled customers yet.
            </div>
          )}
        </div>
      </div>

      {selected && <CustomerDetailPanel customer={selected} onClose={() => setSelectedId(null)} />}
    </div>
  );
}
