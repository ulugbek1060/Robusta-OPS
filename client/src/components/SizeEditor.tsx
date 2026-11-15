import { SIZE_IDS, SIZE_LABELS, enabledSizes, type MenuItem, type MenuSize, type SizeId } from '../types/menuItem';
import { sum } from '../lib/format';
import { useT } from '../i18n/I18nContext';

/** One size as the form edits it — text boxes hold what was typed. */
export interface SizeRow {
  id: SizeId;
  enabled: boolean;
  price: string;
  volumeMl: string;
}

/** Always S, M and L, filled from the item where it has them. */
export function sizeRowsOf(item: Pick<MenuItem, 'sizes'> | null): SizeRow[] {
  return SIZE_IDS.map((id) => {
    const s = item?.sizes?.find((x) => x.id === id);
    return {
      id,
      enabled: s?.enabled ?? false,
      price: s && s.price > 0 ? String(s.price) : '',
      volumeMl: s?.volumeMl ? String(s.volumeMl) : '',
    };
  });
}

/** What is sent to the server. Rows never touched (off, no price, no volume) are left out. */
export function sizePayload(rows: SizeRow[]): MenuSize[] {
  return rows
    .filter((r) => r.enabled || r.price.trim() || r.volumeMl.trim())
    .map((r) => ({
      id: r.id,
      enabled: r.enabled,
      price: r.price.trim() ? Number(r.price) : 0,
      volumeMl: r.volumeMl.trim() ? Number(r.volumeMl) : null,
    }));
}

/** The default size among rows that are on: M, else the smallest (matches the server). */
export function defaultRow(rows: SizeRow[]): SizeRow | null {
  const on = rows.filter((r) => r.enabled);
  return on.find((r) => r.id === 'm') ?? on[0] ?? null;
}

/** A size that is on needs a price above zero. Returns the first that does not have one. */
export function sizeMissingPrice(rows: SizeRow[]): SizeRow | null {
  return rows.find((r) => r.enabled && !(Number(r.price) > 0)) ?? null;
}

/**
 * The S / M / L block of the item editor: a switch, a price and an optional
 * volume per size. A size that is switched off keeps its price for later.
 */
export function SizeEditor({ rows, onChange }: { rows: SizeRow[]; onChange: (rows: SizeRow[]) => void }) {
  const { t } = useT();
  const set = (id: SizeId, patch: Partial<SizeRow>) => onChange(rows.map((r) => (r.id === id ? { ...r, ...patch } : r)));
  const def = defaultRow(rows);

  return (
    <div>
      <div className="text-muted" style={{ fontSize: 11, letterSpacing: '0.08em', textTransform: 'uppercase', marginBottom: 4 }}>
        {t('sizes.title')}
      </div>
      <div className="text-muted" style={{ fontSize: 12, marginBottom: 8 }}>
        {t('sizes.hint')}
      </div>
      <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
        {rows.map((r) => (
          <div key={r.id} style={{ display: 'grid', gridTemplateColumns: '64px 1fr 96px', gap: 8, alignItems: 'center', opacity: r.enabled ? 1 : 0.7 }}>
            <label className="radio" style={{ gap: 6 }}>
              <input type="checkbox" checked={r.enabled} onChange={(e) => set(r.id, { enabled: e.target.checked })} />
              <strong style={{ fontFamily: 'var(--font-heading)' }}>{SIZE_LABELS[r.id]}</strong>
            </label>
            <input
              className="input"
              type="number"
              min="0"
              step="500"
              value={r.price}
              onChange={(e) => set(r.id, { price: e.target.value })}
              placeholder={t('sizes.pricePlaceholder')}
              aria-label={t('sizes.priceOf', { size: SIZE_LABELS[r.id] })}
            />
            <input
              className="input"
              type="number"
              min="0"
              value={r.volumeMl}
              onChange={(e) => set(r.id, { volumeMl: e.target.value })}
              placeholder={t('sizes.ml')}
              aria-label={t('sizes.volumeOf', { size: SIZE_LABELS[r.id] })}
            />
          </div>
        ))}
      </div>
      {def && (
        <div className="text-muted" style={{ fontSize: 12, marginTop: 6 }}>
          {t('sizes.defaultIs', { size: SIZE_LABELS[def.id] })}
        </div>
      )}
    </div>
  );
}

/**
 * Quick S / M / L switches for a menu list or detail panel. A size with no
 * price yet cannot be switched on here — that is done in the editor.
 */
export function SizeToggles({
  item,
  onToggle,
  busy = false,
}: {
  item: Pick<MenuItem, 'sizes'>;
  onToggle: (sizeId: SizeId, enabled: boolean) => void;
  busy?: boolean;
}) {
  const { t } = useT();
  return (
    <div style={{ display: 'inline-flex', gap: 4 }}>
      {SIZE_IDS.map((id) => {
        const s = item.sizes?.find((x) => x.id === id);
        const priced = !!s && s.price > 0;
        const on = !!s?.enabled;
        const title = !priced ? t('sizes.needsPrice', { size: SIZE_LABELS[id] }) : on ? t('sizes.turnOff', { size: SIZE_LABELS[id], price: sum(s.price) }) : t('sizes.turnOn', { size: SIZE_LABELS[id], price: sum(s.price) });
        return (
          <button
            key={id}
            type="button"
            className={`tag ${on ? 'tag-teal' : 'tag-neutral'}`}
            style={{ cursor: priced && !busy ? 'pointer' : 'not-allowed', border: 0, minWidth: 28, justifyContent: 'center', opacity: on ? 1 : 0.55, textDecoration: on || !priced ? 'none' : 'line-through' }}
            onClick={() => priced && onToggle(id, !on)}
            disabled={busy || !priced}
            title={title}
            aria-pressed={on}
          >
            {SIZE_LABELS[id]}
          </button>
        );
      })}
    </div>
  );
}

/** "S 20 000 · M 25 000 · L 28 000", or the single price for a one-price item. */
export function priceText(item: Pick<MenuItem, 'sizes' | 'price'>): string {
  const on = enabledSizes(item);
  if (on.length === 0) return sum(item.price);
  return on.map((s) => `${SIZE_LABELS[s.id]} ${sum(s.price)}`).join(' · ');
}
