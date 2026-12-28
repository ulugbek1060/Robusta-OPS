import { useEffect, useState } from 'react';
import { Minus, Plus, X } from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { sum } from '../../lib/format';
import { errorMessage } from '../../lib/http';
import { useT } from '../../i18n/I18nContext';
import { PhoneInput } from '../../components/PhoneInput';
import { isPhoneComplete } from '../../lib/phone';
import { SIZE_LABELS, enabledSizes, listedHere, soldHere, type MenuItem, type SizeId } from '../../types/menuItem';
import { api } from '../../lib/api';
import type { GrindId, ShelfProduct, ShelfVariant } from '../../types/product';
import type { MsgKey } from '../../i18n/en';

/** A shelf product's variant on the ticket (docs/products.md). */
interface ShelfPick {
  key: string;
  product: ShelfProduct;
  variant: ShelfVariant;
}

const shelfKey = (productId: string, variantId: string) => `p:${productId}~${variantId}`;

/** One thing that can be put on a ticket: an item, in one of its sizes when it has them. */
interface TicketPick {
  key: string;
  item: MenuItem;
  sizeId?: SizeId;
  label: string;
  price: number;
}

function picksOf(item: MenuItem): TicketPick[] {
  const sizes = enabledSizes(item);
  if (sizes.length === 0) return [{ key: item.id, item, label: item.name, price: item.price }];
  return sizes.map((s) => ({
    key: `${item.id}~${s.id}`,
    item,
    sizeId: s.id,
    label: `${item.name} · ${SIZE_LABELS[s.id]}${s.volumeMl ? ` (${s.volumeMl} ml)` : ''}`,
    price: s.price,
  }));
}

export default function CounterOrderDialog({ onClose }: { onClose: () => void }) {
  const { menu, createOrder } = useAdmin();
  const { flash } = useUi();
  const { t } = useT();

  const [qtyById, setQtyById] = useState<Record<string, number>>({});
  const [customerName, setCustomerName] = useState('');
  const [customerPhone, setCustomerPhone] = useState('');
  const [channel, setChannel] = useState<'counter' | 'kiosk' | 'app'>('counter');
  const [note, setNote] = useState('');
  const [error, setError] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [section, setSection] = useState<'menu' | 'shop'>('menu');
  const [shelf, setShelf] = useState<ShelfProduct[]>([]);
  const [grindByKey, setGrindByKey] = useState<Record<string, GrindId>>({});

  useEffect(() => {
    api.shelf().then((r) => setShelf(r.docs)).catch(() => setShelf([]));
  }, []);

  // As this branch sells them: only what it stocks, at its own prices.
  const available = menu.filter((m) => m.available && !m.archived && listedHere(m)).map(soldHere);
  const picks = available.flatMap(picksOf);
  const byKey = new Map(picks.map((p) => [p.key, p]));
  const lines = Object.entries(qtyById).filter(([key, qty]) => qty > 0 && byKey.has(key));

  // Only what is on sale and on this branch's shelf right now.
  const shelfPicks: ShelfPick[] = shelf
    .filter((p) => p.active)
    .flatMap((p) => p.variants.filter((v) => v.enabled && v.free > 0).map((v) => ({ key: shelfKey(p.id, v.id), product: p, variant: v })));
  const shelfByKey = new Map(shelfPicks.map((p) => [p.key, p]));
  const shelfLines = Object.entries(qtyById).filter(([key, qty]) => qty > 0 && shelfByKey.has(key));

  const total =
    lines.reduce((a, [key, qty]) => a + (byKey.get(key)?.price ?? 0) * qty, 0) +
    shelfLines.reduce((a, [key, qty]) => a + (shelfByKey.get(key)?.variant.price ?? 0) * qty, 0);

  const bump = (id: string, delta: number, max = Infinity) =>
    setQtyById((prev) => ({ ...prev, [id]: Math.min(max, Math.max(0, (prev[id] || 0) + delta)) }));
  const grindOf = (pick: ShelfPick): GrindId | undefined => {
    const options = pick.product.grindOptions;
    if (!options.length) return undefined;
    return grindByKey[pick.key] ?? (options.includes('whole') ? 'whole' : options[0]);
  };

  const submit = async () => {
    if (lines.length === 0 && shelfLines.length === 0) {
      setError(t('counter.addOne'));
      return;
    }
    if (customerPhone && !isPhoneComplete(customerPhone)) {
      setError(t('common.phoneIncomplete'));
      return;
    }
    setSubmitting(true);
    setError('');
    try {
      const order = await createOrder({
        channel,
        customerName: customerName.trim() || t('counter.walkIn'),
        customerPhone,
        note: note.trim(),
        lines: [
          ...lines.map(([key, qty]) => {
            const p = byKey.get(key)!;
            return { menuItemId: p.item.id, qty, ...(p.sizeId ? { sizeId: p.sizeId } : {}) };
          }),
          ...shelfLines.map(([key, qty]) => {
            const p = shelfByKey.get(key)!;
            const grind = grindOf(p);
            return { kind: 'product' as const, productId: p.product.id, variantId: p.variant.id, qty, ...(grind ? { grind } : {}) };
          }),
        ],
      });
      flash(t('counter.placed', { id: order.id }));
      onClose();
    } catch (err) {
      setError(errorMessage(err, t('counter.failed')));
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <div className="dialog" onClick={(e) => e.stopPropagation()}>
        <div style={{ display: 'flex', alignItems: 'baseline' }}>
          <h3 style={{ fontSize: 18, margin: 0 }}>{t('admin.counterOrder')}</h3>
          <button className="btn btn-ghost btn-icon" onClick={onClose} style={{ marginLeft: 'auto' }}>
            <X />
          </button>
        </div>

        {shelfPicks.length > 0 && (
          <div style={{ display: 'flex', gap: 4 }} role="tablist">
            {(['menu', 'shop'] as const).map((k) => (
              <button key={k} type="button" role="tab" aria-selected={section === k} className={`tag ${section === k ? 'tag-teal' : 'tag-neutral'}`} style={{ border: 0, cursor: 'pointer', fontSize: 13, padding: '5px 12px' }} onClick={() => setSection(k)}>
                {k === 'menu' ? t('counter.drinks') : t('counter.shop')}
                {k === 'shop' && shelfLines.length > 0 ? ` · ${shelfLines.reduce((a, [, q]) => a + q, 0)}` : ''}
              </button>
            ))}
          </div>
        )}

        {section === 'shop' && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 8, maxHeight: 280, overflowY: 'auto' }}>
            {shelfPicks.map((pick) => {
              const qty = qtyById[pick.key] || 0;
              const grind = grindOf(pick);
              return (
                <div key={pick.key} style={{ display: 'flex', alignItems: 'center', gap: 10, padding: '8px 4px', borderBottom: '1px solid var(--color-divider)' }}>
                  <div className="min-w-0" style={{ flex: 1 }}>
                    <div style={{ fontSize: 14 }}>
                      {pick.product.name} · {pick.variant.label}
                    </div>
                    <div className="text-muted fs-12">
                      {sum(pick.variant.price)} · {t('counter.left', { n: pick.variant.free })}
                    </div>
                    {grind && (
                      <select
                        className="input"
                        style={{ width: 'auto', height: 28, fontSize: 12, marginTop: 4, padding: '0 8px' }}
                        value={grind}
                        aria-label={t('counter.grind')}
                        onChange={(e) => setGrindByKey((g) => ({ ...g, [pick.key]: e.target.value as GrindId }))}
                      >
                        {pick.product.grindOptions.map((g) => (
                          <option key={g} value={g}>
                            {t(`grind.${g}` as MsgKey)}
                          </option>
                        ))}
                      </select>
                    )}
                  </div>
                  <button className="btn btn-secondary btn-icon" onClick={() => bump(pick.key, -1)} disabled={qty === 0}>
                    <Minus />
                  </button>
                  <span style={{ minWidth: 20, textAlign: 'center', fontFamily: 'var(--font-heading)' }}>{qty}</span>
                  <button className="btn btn-secondary btn-icon" onClick={() => bump(pick.key, 1, pick.variant.free)} disabled={qty >= pick.variant.free}>
                    <Plus />
                  </button>
                </div>
              );
            })}
          </div>
        )}

        <div style={{ display: section === 'menu' ? 'flex' : 'none', flexDirection: 'column', gap: 8, maxHeight: 280, overflowY: 'auto' }}>
          {picks.map(({ key, item, label, price }) => {
            const qty = qtyById[key] || 0;
            return (
              <div key={key} style={{ display: 'flex', alignItems: 'center', gap: 10, padding: '8px 4px', borderBottom: '1px solid var(--color-divider)' }}>
                <div className="min-w-0" style={{ flex: 1 }}>
                  <div style={{ fontSize: 14 }}>{label}</div>
                  <div className="text-muted fs-12">
                    {sum(price)} · {t(`category.${item.category}`)}
                  </div>
                </div>
                <button className="btn btn-secondary btn-icon" onClick={() => bump(key, -1)} disabled={qty === 0}>
                  <Minus />
                </button>
                <span style={{ minWidth: 20, textAlign: 'center', fontFamily: 'var(--font-heading)' }}>{qty}</span>
                <button className="btn btn-secondary btn-icon" onClick={() => bump(key, 1)}>
                  <Plus />
                </button>
              </div>
            );
          })}
          {available.length === 0 && <div className="text-muted fs-13" style={{ padding: '20px 0' }}>{t('counter.noItems')}</div>}
        </div>

        <div className="field">
          <label>{t('counter.channel')}</label>
          <select className="input" value={channel} onChange={(e) => setChannel(e.target.value as typeof channel)}>
            <option value="counter">{t('channel.counter')}</option>
            <option value="kiosk">{t('channel.kiosk')}</option>
            <option value="app">{t('channel.app')}</option>
          </select>
        </div>
        <div className="ow-form-row">
          <div className="field">
            <label>{t('counter.customerName')}</label>
            <input className="input" value={customerName} onChange={(e) => setCustomerName(e.target.value)} placeholder={t('counter.walkIn')} />
          </div>
          <div className="field">
            <label>{t('counter.phone')}</label>
            <PhoneInput value={customerPhone} onChange={setCustomerPhone} />
            <span className="text-muted fs-12">{t('counter.optional')}</span>
          </div>
        </div>
        <div className="field">
          <label>{t('counter.note')}</label>
          <input className="input" value={note} onChange={(e) => setNote(e.target.value)} placeholder={t('counter.notePlaceholder')} />
        </div>

        {error && <div className="fs-13" style={{ color: '#c0392b' }}>{error}</div>}

        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 18 }}>{sum(total)}</div>
          <button className="btn btn-primary" style={{ marginLeft: 'auto' }} onClick={submit} disabled={submitting}>
            {submitting ? t('counter.placing') : t('counter.place')}
          </button>
        </div>
      </div>
    </div>
  );
}
