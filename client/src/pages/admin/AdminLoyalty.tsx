import { useState } from 'react';
import { useAdmin } from './AdminContext';
import CustomerDetailPanel from './CustomerDetailPanel';
import { useT } from '../../i18n/I18nContext';
import { intlLocale } from '../../i18n/lang';

const TIERS = [
  { key: 'regular', from: 0 },
  { key: 'silver', from: 100 },
  { key: 'gold', from: 300 },
] as const;

export default function AdminLoyalty() {
  const { customers } = useAdmin();
  const { t, lang } = useT();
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
              {t('loyalty.outstanding')}
            </div>
            <div style={{ fontFamily: 'var(--font-heading)', fontSize: 26, margin: '6px 0 2px' }}>{totalPoints.toLocaleString(intlLocale(lang))}</div>
          </div>
          <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: '18px 20px', boxShadow: 'var(--shadow-sm)' }}>
            <div className="text-muted" style={{ fontSize: 12 }}>
              {t('loyalty.enrolled')}
            </div>
            <div style={{ fontFamily: 'var(--font-heading)', fontSize: 26, margin: '6px 0 2px' }}>{customers.length}</div>
          </div>
        </div>

        <div style={{ display: 'flex', gap: 12, marginBottom: 16, flexWrap: 'wrap' }}>
          {TIERS.map((tier) => (
            <div key={tier.key} style={{ flex: '1 1 200px', background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 16, boxShadow: 'var(--shadow-sm)' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 6 }}>
                <span style={{ fontFamily: 'var(--font-heading)', fontSize: 14 }}>{t(`loyalty.tier.${tier.key}`)}</span>
                <span className="tag tag-teal">{t('loyalty.from', { n: tier.from })}</span>
              </div>
              <div className="text-muted" style={{ fontSize: 12 }}>
                {t(`loyalty.perk.${tier.key}`)}
              </div>
            </div>
          ))}
        </div>

        <div className="ad-scroll" style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)', padding: '4px 16px 12px' }}>
          <table className="table" style={{ minWidth: 560 }}>
            <thead>
              <tr>
                <th>{t('col.customer')}</th>
                <th>{t('col.tier')}</th>
                <th>{t('col.points')}</th>
              </tr>
            </thead>
            <tbody>
              {ranked.map((c) => {
                const tier = tierFor(c.loyaltyPoints);
                return (
                  <tr key={c.id} onClick={() => setSelectedId(c.id)} style={{ cursor: 'pointer', background: c.id === selectedId ? 'color-mix(in srgb, var(--color-accent) 6%, transparent)' : undefined }}>
                    <td style={{ fontSize: 14, fontFamily: 'var(--font-heading)' }}>{c.name}</td>
                    <td>
                      <span className="tag tag-neutral">{t(`loyalty.tier.${tier.key}`)}</span>
                    </td>
                    <td style={{ fontSize: 14 }}>{c.loyaltyPoints}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
          {ranked.length === 0 && (
            <div className="text-muted" style={{ padding: 40, textAlign: 'center', fontSize: 14 }}>
              {t('loyalty.empty')}
            </div>
          )}
        </div>
      </div>

      {selected && <CustomerDetailPanel customer={selected} onClose={() => setSelectedId(null)} />}
    </div>
  );
}
