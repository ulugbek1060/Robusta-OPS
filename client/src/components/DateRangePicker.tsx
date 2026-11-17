import { useCallback, useState } from 'react';
import { useT } from '../i18n/I18nContext';

/** A period as the server reads it: inclusive `YYYY-MM-DD` days at the branch (UTC+5). */
export interface DateRange {
  from: string;
  to: string;
}

const OFFSET_MS = 5 * 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

/** Today at the branch (Tashkent time), whatever the browser's own zone. */
function branchToday(): Date {
  const now = new Date(Date.now() + OFFSET_MS);
  return new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()));
}

const iso = (d: Date) => d.toISOString().slice(0, 10);
const daysAgo = (n: number) => iso(new Date(branchToday().getTime() - n * DAY_MS));

export const PRESETS = ['today', 'yesterday', 'd7', 'd30', 'month', 'lastMonth', 'year'] as const;
export type Preset = (typeof PRESETS)[number];

export function presetRange(p: Preset): DateRange {
  const t = branchToday();
  const y = t.getUTCFullYear();
  const m = t.getUTCMonth();
  switch (p) {
    case 'today':
      return { from: iso(t), to: iso(t) };
    case 'yesterday':
      return { from: daysAgo(1), to: daysAgo(1) };
    case 'd7':
      return { from: daysAgo(6), to: iso(t) };
    case 'd30':
      return { from: daysAgo(29), to: iso(t) };
    case 'month':
      return { from: iso(new Date(Date.UTC(y, m, 1))), to: iso(t) };
    case 'lastMonth':
      return { from: iso(new Date(Date.UTC(y, m - 1, 1))), to: iso(new Date(Date.UTC(y, m, 0))) };
    case 'year':
      return { from: iso(new Date(Date.UTC(y, 0, 1))), to: iso(t) };
  }
}

function readUrl(): DateRange | null {
  const q = new URLSearchParams(window.location.search);
  const from = q.get('from');
  const to = q.get('to');
  return from && to && /^\d{4}-\d{2}-\d{2}$/.test(from) && /^\d{4}-\d{2}-\d{2}$/.test(to) ? { from, to } : null;
}

/**
 * The period, kept in the address bar (`?from=&to=`) so a refresh or a shared
 * link opens the same report. Starts at the last 30 days.
 */
export function useDateRange(): [DateRange, (r: DateRange) => void] {
  const [range, setRange] = useState<DateRange>(() => readUrl() ?? presetRange('d30'));
  const set = useCallback((r: DateRange) => {
    setRange(r);
    const url = new URL(window.location.href);
    url.searchParams.set('from', r.from);
    url.searchParams.set('to', r.to);
    window.history.replaceState(null, '', url);
  }, []);
  return [range, set];
}

/** Quick periods (Today, 7 days, This month…) and two dates for any other. */
export default function DateRangePicker({ value, onChange }: { value: DateRange; onChange: (r: DateRange) => void }) {
  const { t } = useT();
  const active = PRESETS.find((p) => {
    const r = presetRange(p);
    return r.from === value.from && r.to === value.to;
  });
  return (
    <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap', alignItems: 'center' }}>
      {PRESETS.map((p) => (
        <button
          key={p}
          type="button"
          className={`tag ${active === p ? 'tag-teal' : 'tag-neutral'}`}
          style={{ border: 0, cursor: 'pointer' }}
          onClick={() => onChange(presetRange(p))}
        >
          {t(`range.${p}`)}
        </button>
      ))}
      <span style={{ display: 'inline-flex', gap: 4, alignItems: 'center' }}>
        <input
          className="input"
          type="date"
          value={value.from}
          max={value.to}
          aria-label={t('range.from')}
          onChange={(e) => e.target.value && onChange({ ...value, from: e.target.value })}
          style={{ width: 'auto', height: 32 }}
        />
        <span className="text-muted">–</span>
        <input
          className="input"
          type="date"
          value={value.to}
          min={value.from}
          aria-label={t('range.to')}
          onChange={(e) => e.target.value && onChange({ ...value, to: e.target.value })}
          style={{ width: 'auto', height: 32 }}
        />
      </span>
    </div>
  );
}
