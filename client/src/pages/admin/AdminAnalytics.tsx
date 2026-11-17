import { useEffect, useState } from 'react';
import { api, type AnalyticsSummary } from '../../lib/api';
import { sum } from '../../lib/format';
import { useT } from '../../i18n/I18nContext';

type RangeDays = 7 | 30 | 90;

export default function AdminAnalytics() {
  const { t } = useT();
  const [range, setRange] = useState<RangeDays>(30);
  const [data, setData] = useState<AnalyticsSummary | null>(null);

  useEffect(() => {
    let live = true;
    api.analyticsSummary(range).then((s) => {
      if (live) setData(s);
    });
    return () => {
      live = false;
    };
  }, [range]);

  if (!data) return <div className="text-muted">{t('common.loading')}</div>;

  const bMax = Math.max(...data.buckets.map((b) => b.revenue), 1);
  const bucketCount = data.buckets.length;
  const bw = 720 / bucketCount;
  const bars = data.buckets.map((b, i) => {
    const h = Math.max(2, Math.round((b.revenue / bMax) * 190));
    return { x: Math.round(i * bw + bw * 0.16), y: 200 - h, w: Math.round(bw * 0.68), h, fill: i === bucketCount - 1 ? 'var(--color-accent)' : 'var(--color-neutral-700)' };
  });
  const chartTicks = data.buckets.filter((_, i) => i % Math.ceil(bucketCount / 4) === 0).map((b) => b.date.slice(5));

  const topMax = data.topItems.length ? data.topItems[0].revenue : 1;
  const channelMax = Math.max(...Object.values(data.perChannel).map((c) => c.revenue), 1);

  const kpis = [
    { label: t('analytics.revenueDays', { n: range }), value: sum(data.revenue) },
    { label: t('analytics.completed'), value: String(data.orders) },
    { label: t('analytics.avg'), value: sum(data.avgOrder) },
    { label: t('analytics.units'), value: String(data.unitsSold) },
  ];

  return (
    <div>
      <div style={{ display: 'flex', justifyContent: 'flex-end', marginBottom: 16 }}>
        <select className="input" value={range} onChange={(e) => setRange(Number(e.target.value) as RangeDays)} style={{ width: 'auto' }}>
          {([7, 30, 90] as const).map((d) => (
            <option key={d} value={d}>
              {t('analytics.lastDays', { n: d })}
            </option>
          ))}
        </select>
      </div>

      <div className="ad-kpi" style={{ marginBottom: 16 }}>
        {kpis.map((k) => (
          <div key={k.label} style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: '18px 20px', boxShadow: 'var(--shadow-sm)' }}>
            <div className="text-muted" style={{ fontSize: 12 }}>
              {k.label}
            </div>
            <div style={{ fontFamily: 'var(--font-heading)', fontSize: 26, margin: '6px 0 2px', letterSpacing: '-0.02em' }}>{k.value}</div>
          </div>
        ))}
      </div>

      <div className="ad-two" style={{ marginBottom: 16 }}>
        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 20, boxShadow: 'var(--shadow-sm)' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 16 }}>
            <h3 style={{ fontSize: 17, margin: 0 }}>{t('analytics.revenueLast', { n: range })}</h3>
            <span className="text-muted" style={{ fontSize: 12 }}>
              {t('analytics.total', { amount: sum(data.revenue) })}
            </span>
          </div>
          <svg viewBox="0 0 720 220" preserveAspectRatio="none" style={{ width: '100%', height: 220, display: 'block' }}>
            {[0, 1, 2, 3].map((i) => (
              <line key={i} x1={0} y1={10 + i * 63} x2={720} y2={10 + i * 63} stroke="var(--color-neutral-800)" strokeWidth={1} />
            ))}
            {bars.map((b, i) => (
              <rect key={i} x={b.x} y={b.y} width={b.w} height={b.h} rx={3} fill={b.fill} />
            ))}
          </svg>
          <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: 8 }}>
            {chartTicks.map((tick, i) => (
              <span key={i} className="text-muted" style={{ fontSize: 11 }}>
                {tick}
              </span>
            ))}
          </div>
        </div>
        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 20, boxShadow: 'var(--shadow-sm)' }}>
          <h3 style={{ fontSize: 17, margin: '0 0 14px' }}>{t('analytics.topSellers')}</h3>
          <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
            {data.topItems.map((item) => (
              <div key={item.name}>
                <div style={{ display: 'flex', justifyContent: 'space-between', gap: 12, fontSize: 13, marginBottom: 5 }}>
                  <span>{item.name}</span>
                  <span className="text-muted">{sum(item.revenue)}</span>
                </div>
                <div style={{ height: 5, borderRadius: 3, background: 'var(--color-neutral-900)' }}>
                  <div style={{ height: 5, borderRadius: 3, background: 'var(--color-accent)', width: `${Math.round((item.revenue / topMax) * 100)}%` }} />
                </div>
                <div className="text-muted" style={{ fontSize: 11, marginTop: 4 }}>
                  {t('analytics.sold', { n: item.units })}
                </div>
              </div>
            ))}
            {data.topItems.length === 0 && <div className="text-muted" style={{ fontSize: 13 }}>{t('analytics.noSales')}</div>}
          </div>
        </div>
      </div>

      <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 20, boxShadow: 'var(--shadow-sm)' }}>
        <h3 style={{ fontSize: 17, margin: '0 0 14px' }}>{t('analytics.byChannel')}</h3>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
          {(Object.keys(data.perChannel) as (keyof typeof data.perChannel)[]).map((c) => {
            const s = data.perChannel[c];
            return (
              <div key={c}>
                <div style={{ display: 'flex', justifyContent: 'space-between', gap: 12, fontSize: 13, marginBottom: 5 }}>
                  <span>{t(`channel.${c}`)}</span>
                  <span className="text-muted">
                    {sum(s.revenue)} · {t('analytics.tickets', { n: s.orders })}
                  </span>
                </div>
                <div style={{ height: 5, borderRadius: 3, background: 'var(--color-neutral-900)' }}>
                  <div style={{ height: 5, borderRadius: 3, background: 'var(--color-accent)', width: `${Math.round((s.revenue / channelMax) * 100)}%` }} />
                </div>
              </div>
            );
          })}
        </div>
      </div>

      {/* Shelf goods, apart from drinks (docs/products.md). */}
      {data.shop && data.shop.units > 0 && (
        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 20, boxShadow: 'var(--shadow-sm)', marginTop: 16 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: 14, gap: 12, flexWrap: 'wrap' }}>
            <h3 style={{ fontSize: 17, margin: 0 }}>{t('analytics.shop')}</h3>
            <span className="text-muted" style={{ fontSize: 12 }}>
              {sum(data.shop.revenue)} · {t('analytics.shopHint', { n: data.shop.units })}
            </span>
          </div>
          <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
            {data.shop.topProducts.map((item) => (
              <div key={item.name}>
                <div style={{ display: 'flex', justifyContent: 'space-between', gap: 12, fontSize: 13, marginBottom: 5 }}>
                  <span>{item.name}</span>
                  <span className="text-muted">{sum(item.revenue)}</span>
                </div>
                <div style={{ height: 5, borderRadius: 3, background: 'var(--color-neutral-900)' }}>
                  <div style={{ height: 5, borderRadius: 3, background: 'var(--color-accent)', width: `${Math.round((item.revenue / (data.shop?.topProducts[0]?.revenue || 1)) * 100)}%` }} />
                </div>
                <div className="text-muted" style={{ fontSize: 11, marginTop: 4 }}>
                  {t('analytics.sold', { n: item.units })}
                </div>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}
