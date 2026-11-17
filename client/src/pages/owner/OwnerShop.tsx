import { useCallback, useEffect, useMemo, useState } from 'react';
import { Plus, Package, Image as ImageIcon, X } from '@phosphor-icons/react';
import { ownerApi } from '../../lib/ownerApi';
import { errorMessage } from '../../lib/http';
import { sum } from '../../lib/format';
import { useUi } from '../../state/UiContext';
import { useT } from '../../i18n/I18nContext';
import { PRODUCT_CATEGORIES, type Product, type StockMatrix, type StockRow } from '../../types/product';
import ProductEditorDialog from './ProductEditorDialog';
import StockMoves, { type MovesQuery } from '../../components/shop/StockMoves';

type SubTab = 'products' | 'stock' | 'history';

/** "Fewer than this left" — matches the server's LOW_STOCK. */
const LOW = 3;

/**
 * The owner's shop (docs/products.md): the catalogue of shelf goods, how many
 * each branch has, and every change to those counts.
 */
export default function OwnerShop() {
  const { t } = useT();
  const [tab, setTab] = useState<SubTab>('products');

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div style={{ display: 'flex', gap: 4 }} role="tablist">
        {(['products', 'stock', 'history'] as const).map((k) => (
          <button key={k} role="tab" aria-selected={tab === k} className={`tag ${tab === k ? 'tag-teal' : 'tag-neutral'}`} style={{ border: 0, cursor: 'pointer', fontSize: 13, padding: '6px 12px' }} onClick={() => setTab(k)}>
            {t(`shop.tab.${k}`)}
          </button>
        ))}
      </div>
      {tab === 'products' && <ProductsTab />}
      {tab === 'stock' && <StockTab />}
      {tab === 'history' && <HistoryTab />}
    </div>
  );
}

function ProductsTab() {
  const { t } = useT();
  const [products, setProducts] = useState<Product[] | null>(null);
  const [error, setError] = useState('');
  const [q, setQ] = useState('');
  const [category, setCategory] = useState('');
  const [editing, setEditing] = useState<Product | null>(null);
  const [creating, setCreating] = useState(false);

  const load = useCallback(() => {
    ownerApi
      .allProducts()
      .then(setProducts)
      .catch((err) => setError(errorMessage(err, t('common.somethingWrong'))));
  }, [t]);
  useEffect(load, [load]);

  const rows = useMemo(() => {
    const term = q.toLowerCase().trim();
    return (products ?? [])
      .filter((p) => !category || p.category === category)
      .filter((p) => !term || `${p.name} ${p.origin} ${p.variants.map((v) => `${v.sku} ${v.barcode}`).join(' ')}`.toLowerCase().includes(term));
  }, [products, q, category]);

  return (
    <>
      <div style={{ display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap' }}>
        <input className="input" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('shop.search')} style={{ width: 'auto', flex: '1 1 200px', minWidth: 0 }} />
        <select className="input" value={category} onChange={(e) => setCategory(e.target.value)} style={{ width: 'auto' }}>
          <option value="">{t('ownerMenu.allCategories')}</option>
          {PRODUCT_CATEGORIES.map((c) => (
            <option key={c} value={c}>
              {t(`pcat.${c}`)}
            </option>
          ))}
        </select>
        <button className="btn btn-primary" onClick={() => setCreating(true)} style={{ gap: 6 }}>
          <Plus /> {t('shop.newProduct')}
        </button>
      </div>

      {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}
      {!products && !error && <div className="text-muted" style={{ padding: '40px 0', textAlign: 'center' }}>{t('common.loading')}</div>}

      {products && rows.length === 0 && (
        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 32, boxShadow: 'var(--shadow-sm)', textAlign: 'center' }}>
          <Package style={{ fontSize: 28, opacity: 0.5 }} />
          <h3 style={{ fontSize: 18, margin: '6px 0' }}>{products.length === 0 ? t('shop.empty') : t('ownerMenu.nothing')}</h3>
          <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>{products.length === 0 ? t('shop.emptyHint') : t('ownerMenu.nothingHint')}</p>
        </div>
      )}

      <div className="ow-menu-grid">
        {rows.map((p) => {
          const on = p.variants.filter((v) => v.enabled);
          const from = Math.min(...(on.length ? on : p.variants).map((v) => v.price));
          const free = p.variants.reduce((a, v) => a + (v.stock?.free ?? 0), 0);
          return (
            <article key={p.id} className="ow-menu-card" onClick={() => setEditing(p)} style={p.active ? undefined : { opacity: 0.6 }}>
              <div style={{ height: 116, borderRadius: 'var(--radius-sm)', background: 'var(--color-neutral-900)', display: 'grid', placeItems: 'center', overflow: 'hidden' }}>
                {p.imageUrls[0] ? <img src={p.imageUrls[0]} alt={p.name} loading="lazy" style={{ width: '100%', height: '100%', objectFit: 'cover' }} /> : <ImageIcon style={{ fontSize: 22, opacity: 0.4 }} />}
              </div>
              <div style={{ display: 'flex', alignItems: 'flex-start', gap: 10 }}>
                <div style={{ minWidth: 0 }}>
                  <h3 style={{ fontSize: 16, margin: '0 0 2px' }}>{p.name}</h3>
                  <span className="tag tag-neutral">{t(`pcat.${p.category}`)}</span>
                  {p.roast && <span className="tag tag-outline" style={{ marginLeft: 4 }}>{t(`roast.${p.roast}`)}</span>}
                </div>
                <div style={{ marginLeft: 'auto', fontFamily: 'var(--font-heading)', fontSize: 15, flexShrink: 0, textAlign: 'right' }}>{t('shop.from', { price: sum(from) })}</div>
              </div>
              {p.origin && <div className="text-muted" style={{ fontSize: 13 }}>{p.origin}</div>}
              <div className="text-muted" style={{ fontSize: 12 }}>{p.variants.map((v) => (v.enabled ? v.label : `(${v.label})`)).join(' · ')}</div>
              <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginTop: 'auto' }}>
                <span className={`tag ${p.active ? 'tag-teal' : 'tag-danger'}`}>{p.active ? t('shop.active') : t('shop.inactive')}</span>
                <span className={`tag ${free === 0 ? 'tag-danger' : 'tag-outline'}`}>{t('shop.inStock', { n: free })}</span>
                <span className="text-muted" style={{ marginLeft: 'auto', fontSize: 12 }}>{t('common.edit')}</span>
              </div>
            </article>
          );
        })}
      </div>

      {(creating || editing) && (
        <ProductEditorDialog
          product={editing}
          onSaved={load}
          onClose={() => {
            setCreating(false);
            setEditing(null);
          }}
        />
      )}
    </>
  );
}

/** Product × variant rows, one column per branch: how many are free there. */
function StockTab() {
  const { t } = useT();
  const [data, setData] = useState<StockMatrix | null>(null);
  const [error, setError] = useState('');
  const [cell, setCell] = useState<{ branchId: string; productId: string; variantId: string } | null>(null);

  const load = useCallback(() => {
    ownerApi
      .stockMatrix()
      .then(setData)
      .catch((err) => setError(errorMessage(err, t('common.somethingWrong'))));
  }, [t]);
  useEffect(load, [load]);

  const rowOf = (branchId: string, productId: string, variantId: string): StockRow | undefined =>
    data?.rows.find((r) => r.branchId === branchId && r.productId === productId && r.variantId === variantId);

  if (error) return <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>;
  if (!data) return <div className="text-muted" style={{ padding: '40px 0', textAlign: 'center' }}>{t('common.loading')}</div>;

  const editing = cell && {
    ...cell,
    branch: data.branches.find((b) => b.id === cell.branchId)!,
    product: data.products.find((p) => p.id === cell.productId)!,
    row: rowOf(cell.branchId, cell.productId, cell.variantId),
  };

  return (
    <>
      <div className="text-muted" style={{ fontSize: 13, display: 'flex', gap: 14, flexWrap: 'wrap' }}>
        <span>{t('stock.legend')}</span>
        <span><span className="tag tag-accent">{t('stock.lowLegend', { n: LOW })}</span></span>
        <span><span className="tag tag-danger">{t('stock.outLegend')}</span></span>
      </div>
      <div className="ad-scroll" style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)' }}>
        <table className="table" style={{ minWidth: 360 + data.branches.length * 120 }}>
          <thead>
            <tr>
              <th>{t('stock.product')}</th>
              {data.branches.map((b) => (
                <th key={b.id} style={{ textAlign: 'center' }}>{b.name}</th>
              ))}
              <th style={{ textAlign: 'center' }}>{t('common.total')}</th>
            </tr>
          </thead>
          <tbody>
            {data.products.flatMap((p) =>
              p.variants.map((v) => {
                let total = 0;
                return (
                  <tr key={`${p.id}~${v.id}`} style={p.active && v.enabled ? undefined : { opacity: 0.55 }}>
                    <td>
                      <div>{p.name}</div>
                      <div className="text-muted" style={{ fontSize: 12 }}>{v.label} · {sum(v.price)}</div>
                    </td>
                    {data.branches.map((b) => {
                      const r = rowOf(b.id, p.id, v.id);
                      const free = r?.free ?? 0;
                      total += r?.qty ?? 0;
                      const unlisted = r?.listed === false;
                      const cls = unlisted ? 'tag-neutral' : free === 0 ? 'tag-danger' : free < LOW ? 'tag-accent' : 'tag-outline';
                      return (
                        <td key={b.id} style={{ textAlign: 'center' }}>
                          <button
                            className={`tag ${cls}`}
                            style={{ border: 0, cursor: 'pointer', minWidth: 54 }}
                            title={t('stock.cellTitle', { product: p.name, variant: v.label, branch: b.name })}
                            onClick={() => setCell({ branchId: b.id, productId: p.id, variantId: v.id })}
                          >
                            {unlisted ? t('stock.notSold') : r?.reserved ? `${r.qty} (${t('stock.held', { n: r.reserved })})` : (r?.qty ?? 0)}
                          </button>
                          {r?.price != null && !unlisted && <div className="text-muted" style={{ fontSize: 11 }}>{sum(r.price)}</div>}
                        </td>
                      );
                    })}
                    <td style={{ textAlign: 'center', fontFamily: 'var(--font-heading)' }}>{total}</td>
                  </tr>
                );
              })
            )}
          </tbody>
        </table>
      </div>
      <div className="text-muted" style={{ fontSize: 12 }}>{t('stock.countHint')}</div>

      {editing && (
        <StockCellDialog
          title={t('stock.cellTitle', { product: editing.product.name, variant: editing.product.variants.find((v) => v.id === editing.variantId)?.label ?? '', branch: editing.branch.name })}
          chainPrice={editing.product.variants.find((v) => v.id === editing.variantId)?.price ?? 0}
          row={editing.row}
          onClose={() => setCell(null)}
          onSave={async (patch) => {
            await ownerApi.updateBranchStock(editing.branchId, editing.productId, editing.variantId, patch);
            load();
          }}
        />
      )}
    </>
  );
}

function StockCellDialog({
  title,
  chainPrice,
  row,
  onClose,
  onSave,
}: {
  title: string;
  chainPrice: number;
  row?: StockRow;
  onClose: () => void;
  onSave: (patch: { listed: boolean; price: number | null }) => Promise<void>;
}) {
  const { t } = useT();
  const { flash } = useUi();
  const [listed, setListed] = useState(row?.listed !== false);
  const [price, setPrice] = useState(row?.price != null ? String(row.price) : '');
  const [error, setError] = useState('');

  const save = async (e: React.FormEvent) => {
    e.preventDefault();
    const own = price.trim() === '' ? null : Number(price);
    if (own !== null && !(own > 0)) {
      setError(t('menuForm.required'));
      return;
    }
    try {
      await onSave({ listed, price: own });
      flash(t('stock.saved'));
      onClose();
    } catch (err) {
      setError(errorMessage(err, t('common.somethingWrong')));
    }
  };

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <form className="dialog" onClick={(e) => e.stopPropagation()} onSubmit={save} style={{ maxWidth: 420 }}>
        <div style={{ display: 'flex', alignItems: 'baseline', gap: 8 }}>
          <h3 style={{ fontSize: 16, margin: 0 }}>{title}</h3>
          <button className="btn btn-ghost btn-icon" type="button" onClick={onClose} style={{ marginLeft: 'auto' }}>
            <X />
          </button>
        </div>
        <div className="text-muted" style={{ fontSize: 13 }}>
          {t('shelf.onShelf')}: <strong>{row?.qty ?? 0}</strong> · {t('shelf.held')}: <strong>{row?.reserved ?? 0}</strong>
        </div>
        <label className="radio">
          <input type="checkbox" checked={listed} onChange={(e) => setListed(e.target.checked)} />
          {t('stock.listed')}
        </label>
        <div className="field">
          <label>{t('stock.ownPrice')}</label>
          <input className="input" type="number" min="0" step="500" value={price} onChange={(e) => setPrice(e.target.value)} placeholder={String(chainPrice)} disabled={!listed} />
          <div className="text-muted" style={{ fontSize: 12, marginTop: 4 }}>{t('stock.chainPrice', { price: sum(chainPrice) })}. {t('stock.priceHint')}</div>
        </div>
        {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}
        <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end' }}>
          <button className="btn btn-secondary" type="button" onClick={onClose}>{t('common.cancel')}</button>
          <button className="btn btn-primary" type="submit">{t('common.save')}</button>
        </div>
      </form>
    </div>
  );
}

function HistoryTab() {
  const [branches, setBranches] = useState<{ id: string; name: string }[]>([]);
  useEffect(() => {
    ownerApi.allBranches().then((bs) => setBranches(bs.filter((b) => !b.archived).map((b) => ({ id: b.id, name: b.name })))).catch(() => undefined);
  }, []);
  const load = useCallback((q: MovesQuery) => ownerApi.stockMoves(q), []);
  return <StockMoves load={load} csvUrl={ownerApi.stockMovesCsvUrl} branches={branches} />;
}
