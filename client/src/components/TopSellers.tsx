import { useEffect, useState } from 'react';
import { Fire, Shuffle, Coffee } from '@phosphor-icons/react';
import { ownerApi } from '../lib/ownerApi';
import { sum } from '../lib/format';
import { useT } from '../i18n/I18nContext';
import type { TopSeller } from '../types/branchMenu';

/**
 * The best sellers of the last 30 days as a row of cards — chain-wide, or at
 * [branchId] at its prices. While too little has sold, the server tops the
 * list up with its own random picks of the day; those are marked as picks.
 */
export function TopSellers({ branchId, limit = 8, action }: { branchId?: string; limit?: number; action?: React.ReactNode }) {
  const { t } = useT();
  const [rows, setRows] = useState<TopSeller[] | null>(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    let live = true;
    setRows(null);
    setFailed(false);
    ownerApi
      .topSellers({ branchId, limit })
      .then((r) => live && setRows(r))
      .catch(() => live && setFailed(true));
    return () => {
      live = false;
    };
  }, [branchId, limit]);

  const anyTop = rows?.some((r) => r.reason === 'top') ?? false;

  return (
    <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 20, boxShadow: 'var(--shadow-sm)' }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 10, marginBottom: 4, flexWrap: 'wrap' }}>
        <h3 style={{ fontSize: 18, margin: 0, display: 'flex', alignItems: 'center', gap: 6 }}>
          <Fire weight="fill" style={{ color: 'var(--color-accent)' }} /> {t('top.title')}
        </h3>
        <div style={{ marginLeft: 'auto' }}>{action}</div>
      </div>
      <div className="text-muted" style={{ fontSize: 13, marginBottom: 14 }}>
        {rows && !anyTop ? t('top.allPicked') : t('top.subtitle')}
      </div>

      {failed && <div className="text-muted" style={{ fontSize: 13 }}>{t('common.somethingWrong')}</div>}
      {!rows && !failed && <div className="text-muted" style={{ fontSize: 13 }}>{t('common.loading')}</div>}
      {rows && rows.length === 0 && <div className="text-muted" style={{ fontSize: 13 }}>{t('top.empty')}</div>}

      {rows && rows.length > 0 && (
        <div style={{ display: 'grid', gridAutoFlow: 'column', gridAutoColumns: 'minmax(150px, 170px)', gap: 12, overflowX: 'auto', paddingBottom: 6 }}>
          {rows.map((r, i) => (
            <div key={r.id} style={{ borderRadius: 'var(--radius-md)', overflow: 'hidden', border: '1px solid var(--color-divider)', background: 'var(--color-bg)' }}>
              <div style={{ position: 'relative', aspectRatio: '4 / 3', background: 'var(--color-neutral-900)', display: 'grid', placeItems: 'center' }}>
                {r.imageUrl ? (
                  <img src={r.imageUrl} alt={r.name} loading="lazy" style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
                ) : (
                  <Coffee style={{ fontSize: 28, opacity: 0.4 }} />
                )}
                <span
                  className={`tag ${r.reason === 'top' ? 'tag-teal' : 'tag-neutral'}`}
                  style={{ position: 'absolute', top: 8, left: 8, gap: 4, display: 'inline-flex', alignItems: 'center' }}
                  title={r.reason === 'top' ? t('top.soldTitle') : t('top.pickTitle')}
                >
                  {r.reason === 'top' ? (
                    <>#{i + 1} · {t('top.sold', { n: r.sold })}</>
                  ) : (
                    <>
                      <Shuffle /> {t('top.pick')}
                    </>
                  )}
                </span>
              </div>
              <div style={{ padding: '8px 10px' }}>
                <div style={{ fontSize: 14, fontWeight: 600, whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>{r.name}</div>
                <div className="text-muted" style={{ fontSize: 12, fontVariantNumeric: 'tabular-nums' }}>
                  {r.sizes.length > 0 ? r.sizes.map((s) => `${s.label} ${sum(s.price)}`).join(' · ') : sum(r.price)}
                </div>
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
