import { useCallback, useEffect, useMemo, useState } from 'react';
import { Package, Barcode, X, Info } from '@phosphor-icons/react';
import { api, type ShelfMove } from '../../lib/api';
import { errorMessage } from '../../lib/http';
import { sum } from '../../lib/format';
import { useUi } from '../../state/UiContext';
import { useT } from '../../i18n/I18nContext';
import { PRODUCT_CATEGORIES, type ShelfProduct, type ShelfVariant } from '../../types/product';
import StockMoves, { type MovesQuery } from '../../components/shop/StockMoves';
import { StatsView, TurnoverView } from '../../components/shop/ShopReports';

type Target = { product: ShelfProduct; variant: ShelfVariant; kind: ShelfMove };

/**
 * The branch's shelf (docs/products.md): how many of each shop product are
 * here, and the three ways staff change a count. Products and prices are the
 * owner's; this page only counts.
 */
export default function AdminShelf() {
  const { t } = useT();
  const { flash } = useUi();
  const [tab, setTab] = useState<'shelf' | 'turnover' | 'stats' | 'history'>('shelf');
  /** Owner and managers: costs, stock value and the reports (docs/shop-cost-and-reports.md). */
  const [costs, setCosts] = useState(false);
  const [docs, setDocs] = useState<ShelfProduct[] | null>(null);
  const [error, setError] = useState('');
  const [q, setQ] = useState('');
  const [category, setCategory] = useState('');
  const [lowOnly, setLowOnly] = useState(false);
  const [code, setCode] = useState('');
  const [target, setTarget] = useState<Target | null>(null);
  const [reloadKey, setReloadKey] = useState(0);

  const load = useCallback(() => {
    api
      .shelf()
      .then((r) => {
        setDocs(r.docs);
        setCosts(!!r.canSeeCosts);
      })
      .catch((err) => setError(errorMessage(err, t('common.somethingWrong'))));
  }, [t]);
  useEffect(load, [load]);

  const rows = useMemo(() => {
    const term = q.toLowerCase().trim();
    return (docs ?? [])
      .filter((p) => !category || p.category === category)
      .filter((p) => !lowOnly || p.variants.some((v) => v.free < 3))
      .filter((p) => !term || `${p.name} ${p.origin} ${p.variants.map((v) => `${v.sku} ${v.barcode}`).join(' ')}`.toLowerCase().includes(term));
  }, [docs, q, category, lowOnly]);

  /** A scanner types the code and presses Enter: open "Receive" for that variant. */
  const scan = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!code.trim()) return;
    try {
      const { product, variantId } = await api.byBarcode(code.trim());
      const variant = product.variants.find((v) => v.id === variantId);
      if (variant) setTarget({ product, variant, kind: 'receive' });
      setCode('');
    } catch (err) {
      flash(errorMessage(err, t('common.somethingWrong')));
    }
  };

  const loadMoves = useCallback((mq: MovesQuery) => api.stockMoves({ page: mq.page, limit: mq.limit, reason: mq.reason, from: mq.from, to: mq.to }), []);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 9, padding: '10px 14px', borderRadius: 'var(--radius-md)', background: 'var(--color-accent-100)', color: 'var(--color-accent-400)', fontSize: 13 }}>
        <Info weight="fill" style={{ flexShrink: 0 }} />
        <span>{t('shelf.banner')}</span>
      </div>

      <div style={{ display: 'flex', gap: 4 }} role="tablist">
        {(costs ? (['shelf', 'turnover', 'stats', 'history'] as const) : (['shelf', 'history'] as const)).map((k) => (
          <button key={k} role="tab" aria-selected={tab === k} className={`tag ${tab === k ? 'tag-teal' : 'tag-neutral'}`} style={{ border: 0, cursor: 'pointer', fontSize: 13, padding: '6px 12px' }} onClick={() => setTab(k)}>
            {k === 'shelf' ? t('nav.shelf') : k === 'history' ? t('shelf.history') : t(`shop.tab.${k}`)}
          </button>
        ))}
      </div>

      {tab === 'history' && <StockMoves load={loadMoves} csvUrl={(p) => api.stockMovesCsvUrl({ reason: p.reason, from: p.from, to: p.to })} reloadKey={reloadKey} />}
      {tab === 'turnover' && costs && <TurnoverView load={api.turnover} csvUrl={api.turnoverCsvUrl} />}
      {tab === 'stats' && costs && <StatsView load={api.shopStats} />}

      {tab === 'shelf' && (
        <>
          <div style={{ display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap' }}>
            <input className="input" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('shop.search')} style={{ width: 'auto', flex: '1 1 180px', minWidth: 0 }} />
            <select className="input" value={category} onChange={(e) => setCategory(e.target.value)} style={{ width: 'auto' }}>
              <option value="">{t('ownerMenu.allCategories')}</option>
              {PRODUCT_CATEGORIES.map((c) => (
                <option key={c} value={c}>
                  {t(`pcat.${c}`)}
                </option>
              ))}
            </select>
            <button className={`tag ${lowOnly ? 'tag-accent' : 'tag-neutral'}`} style={{ border: 0, cursor: 'pointer' }} onClick={() => setLowOnly((v) => !v)} aria-pressed={lowOnly}>
              {t('shelf.lowOnly')}
            </button>
            <form onSubmit={scan} style={{ display: 'flex', gap: 6, alignItems: 'center', flex: '0 1 220px' }}>
              <Barcode style={{ fontSize: 18, flexShrink: 0 }} />
              <input className="input" value={code} onChange={(e) => setCode(e.target.value)} placeholder={t('shelf.scanPlaceholder')} aria-label={t('shelf.scan')} />
            </form>
          </div>
          {costs && docs && (
            <div className="text-muted" style={{ fontSize: 13 }}>
              {t('shelf.value', { value: sum(docs.reduce((a, p) => a + p.variants.reduce((b, v) => b + (v.stockValue ?? 0), 0), 0)) })}
            </div>
          )}

          {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}
          {!docs && !error && <div className="text-muted" style={{ padding: '40px 0', textAlign: 'center' }}>{t('common.loading')}</div>}
          {docs && rows.length === 0 && (
            <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 32, boxShadow: 'var(--shadow-sm)', textAlign: 'center' }}>
              <Package style={{ fontSize: 28, opacity: 0.5 }} />
              <h3 style={{ fontSize: 18, margin: '6px 0 0' }}>{docs.length === 0 ? t('shelf.empty') : t('ownerMenu.nothing')}</h3>
            </div>
          )}

          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            {rows.map((p) => (
              <section key={p.id} style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)', padding: 14, display: 'flex', flexDirection: 'column', gap: 8 }}>
                <div style={{ display: 'flex', gap: 12, alignItems: 'center' }}>
                  <div style={{ width: 44, height: 44, borderRadius: 'var(--radius-sm)', background: 'var(--color-neutral-900)', overflow: 'hidden', flexShrink: 0, display: 'grid', placeItems: 'center' }}>
                    {p.imageUrls[0] ? <img src={p.imageUrls[0]} alt="" style={{ width: '100%', height: '100%', objectFit: 'cover' }} /> : <Package style={{ opacity: 0.4 }} />}
                  </div>
                  <div style={{ minWidth: 0 }}>
                    <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15 }}>{p.name}</div>
                    <div className="text-muted" style={{ fontSize: 12 }}>
                      {t(`pcat.${p.category}`)}
                      {p.active ? '' : ` · ${t('shop.inactive')}`}
                    </div>
                  </div>
                </div>
                {p.variants.map((v) => (
                  <div key={v.id} className="sh-shelf-row" style={v.enabled ? undefined : { opacity: 0.55 }}>
                    <div style={{ minWidth: 0 }}>
                      <strong>{v.label}</strong> <span className="text-muted">· {sum(v.price)}</span>
                    </div>
                    <div style={{ display: 'flex', gap: 6, alignItems: 'center', flexWrap: 'wrap' }}>
                      <span className={`tag ${v.free === 0 ? 'tag-danger' : v.low ? 'tag-accent' : 'tag-teal'}`} title={t('shelf.free')}>
                        {t('shelf.freeN', { n: v.free })}
                      </span>
                      <span className="text-muted" style={{ fontSize: 12 }}>
                        {t('shelf.onShelf')}: {v.qty}
                        {v.reserved > 0 && <span title={t('shelf.heldHint')}> · {t('shelf.held')}: {v.reserved}</span>}
                        {costs && <span title={t('stock.avgCost')}> · {v.avgCost != null ? t('stock.costShort', { cost: sum(v.avgCost) }) : t('stock.costUnknown')}</span>}
                      </span>
                    </div>
                    <div style={{ display: 'flex', gap: 4, justifyContent: 'flex-end', flexWrap: 'wrap' }}>
                      {(['receive', 'writeoff', 'adjust'] as const).map((kind) => (
                        <button key={kind} className={`btn ${kind === 'receive' ? 'btn-primary' : 'btn-secondary'}`} style={{ height: 32, padding: '0 10px', fontSize: 13 }} onClick={() => setTarget({ product: p, variant: v, kind })}>
                          {t(`shelf.${kind}`)}
                        </button>
                      ))}
                    </div>
                  </div>
                ))}
              </section>
            ))}
          </div>
        </>
      )}

      {target && (
        <MoveDialog
          costs={costs}
          target={target}
          onClose={() => setTarget(null)}
          onDone={() => {
            load();
            setReloadKey((k) => k + 1);
          }}
        />
      )}
    </div>
  );
}

function MoveDialog({ target, costs, onClose, onDone }: { target: Target; costs: boolean; onClose: () => void; onDone: () => void }) {
  const { t } = useT();
  const { flash } = useUi();
  const { product, variant, kind } = target;
  const [qty, setQty] = useState(kind === 'adjust' ? String(variant.qty) : '');
  const [note, setNote] = useState('');
  // A receipt's price of one unit. Pre-filled from the current average for
  // those who may see it; a barista types it from the delivery note.
  const [cost, setCost] = useState(costs && variant.avgCost ? String(variant.avgCost) : '');
  const [supplier, setSupplier] = useState('');
  const [invoiceNo, setInvoiceNo] = useState('');
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    const n = Number(qty);
    if (!Number.isInteger(n) || n < (kind === 'adjust' ? 0 : 1)) {
      setError(t('shelf.qtyInvalid'));
      return;
    }
    if (kind === 'writeoff' && !note.trim()) {
      setError(t('shelf.noteRequired'));
      return;
    }
    setSaving(true);
    setError('');
    try {
      const unitCost = kind === 'receive' && cost.trim() ? Number(cost) : null;
      if (unitCost !== null && !(unitCost > 0)) {
        setError(t('shelf.costInvalid'));
        setSaving(false);
        return;
      }
      await api.moveStock(kind, {
        productId: product.id,
        variantId: variant.id,
        qty: n,
        note: note.trim() || undefined,
        ...(kind === 'receive' ? { unitCost, supplier: supplier.trim(), invoiceNo: invoiceNo.trim() } : {}),
      });
      const name = `${product.name} · ${variant.label}`;
      flash(t(`shelf.done.${kind}`, { n, name }));
      onDone();
      onClose();
    } catch (err) {
      setError(errorMessage(err, t('common.somethingWrong')));
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <form className="dialog" onClick={(e) => e.stopPropagation()} onSubmit={submit} style={{ maxWidth: 400 }}>
        <div style={{ display: 'flex', alignItems: 'baseline', gap: 8 }}>
          <h3 style={{ fontSize: 17, margin: 0 }}>{t(`shelf.${kind}`)}</h3>
          <button className="btn btn-ghost btn-icon" type="button" onClick={onClose} style={{ marginLeft: 'auto' }}>
            <X />
          </button>
        </div>
        <div>
          <div style={{ fontFamily: 'var(--font-heading)' }}>{product.name} · {variant.label}</div>
          <div className="text-muted" style={{ fontSize: 13 }}>
            {t('shelf.onShelf')}: {variant.qty} · {t('shelf.held')}: {variant.reserved} · {t('shelf.free')}: {variant.free}
          </div>
        </div>
        <div className="field">
          <label>{kind === 'adjust' ? t('shelf.countQty') : t('shelf.qty')}</label>
          <input className="input" type="number" min={kind === 'adjust' ? 0 : 1} step="1" autoFocus value={qty} onChange={(e) => setQty(e.target.value)} />
          {kind === 'adjust' && variant.reserved > 0 && (
            <div className="text-muted" style={{ fontSize: 12, marginTop: 4 }}>{t('shelf.adjustHint', { n: variant.reserved })}</div>
          )}
        </div>
        {kind === 'receive' && (
          <>
            <div className="field">
              <label>{t('shelf.unitCost')}</label>
              <input className="input" type="number" min="0" step="500" value={cost} onChange={(e) => setCost(e.target.value)} placeholder={t('counter.optional')} />
              {cost.trim() !== '' && Number(qty) > 0 && Number(cost) > 0 && (
                <div className="text-muted" style={{ fontSize: 12, marginTop: 4 }}>
                  {t('shelf.receiptTotal', { qty, cost: sum(Number(cost)), total: sum(Number(qty) * Number(cost)) })}
                  {costs && variant.avgCost != null && variant.qty > 0 && (
                    <> · {t('shelf.newAvg', { avg: sum(Math.round((variant.qty * variant.avgCost + Number(qty) * Number(cost)) / (variant.qty + Number(qty)))) })}</>
                  )}
                </div>
              )}
            </div>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
              <div className="field">
                <label>{t('batch.supplier')}</label>
                <input className="input" value={supplier} onChange={(e) => setSupplier(e.target.value)} placeholder={t('counter.optional')} />
              </div>
              <div className="field">
                <label>{t('batch.invoiceNo')}</label>
                <input className="input" value={invoiceNo} onChange={(e) => setInvoiceNo(e.target.value)} placeholder={t('counter.optional')} />
              </div>
            </div>
          </>
        )}
        <div className="field">
          <label>{kind === 'writeoff' ? t('shelf.reason') : t('shelf.note')}</label>
          <input className="input" value={note} onChange={(e) => setNote(e.target.value)} placeholder={kind === 'writeoff' ? t('shelf.writeoffPlaceholder') : t('counter.optional')} />
        </div>
        {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}
        <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end' }}>
          <button className="btn btn-secondary" type="button" onClick={onClose}>{t('common.cancel')}</button>
          <button className={`btn ${kind === 'writeoff' ? 'btn-danger' : 'btn-primary'}`} type="submit" disabled={saving}>
            {saving ? t('common.saving') : t(`shelf.${kind}`)}
          </button>
        </div>
      </form>
    </div>
  );
}
