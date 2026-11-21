import { useCallback, useEffect, useMemo, useState } from 'react';
import { Plus, Package, Image as ImageIcon, ArrowCounterClockwise, Archive, ChartBar, Storefront } from '@phosphor-icons/react';
import { ownerApi } from '../../lib/ownerApi';
import { errorMessage } from '../../lib/http';
import { sum } from '../../lib/format';
import { useUi } from '../../state/UiContext';
import { useT } from '../../i18n/I18nContext';
import { PRODUCT_CATEGORIES, type Product } from '../../types/product';
import { useOwner } from './OwnerContext';
import ProductEditorDialog from './ProductEditorDialog';
import { StatsView } from '../../components/shop/ShopReports';

const TABS = [
  { key: 'products', Icon: Storefront },
  { key: 'archive', Icon: Archive },
  { key: 'stats', Icon: ChartBar },
] as const;

type Tab = (typeof TABS)[number]['key'];
type Scope = 'live' | 'archived';

/**
 * The owner's shop (docs/products.md): the catalogue of shelf goods, the
 * archive they can be restored from, and sales statistics across the chain.
 * Branch stock, turnover and movement history live in each branch's Склад.
 */
export default function OwnerShop() {
  const { t } = useT();
  const [tab, setTab] = useState<Tab>('products');

  return (
    <div className="ow-shop">
      <div className="ow-shop-tabs" role="tablist">
        {TABS.map(({ key, Icon }) => (
          <button
            key={key}
            role="tab"
            aria-selected={tab === key}
            className={`tag ${tab === key ? 'tag-teal' : 'tag-neutral'}`}
            onClick={() => setTab(key)}
          >
            <Icon />
            {t(`shop.tab.${key}`)}
          </button>
        ))}
      </div>

      {/* Keyed, so switching between the two reloads the list. */}
      {tab === 'products' && <ProductsTab key="live" scope="live" />}
      {tab === 'archive' && <ProductsTab key="archived" scope="archived" />}
      {tab === 'stats' && <StatsTab />}
    </div>
  );
}

// — Products & archive —

function useProducts(scope: Scope) {
  const { t } = useT();
  const [products, setProducts] = useState<Product[] | null>(null);
  const [error, setError] = useState('');

  const reload = useCallback(() => {
    ownerApi
      .allProducts(scope)
      .then(setProducts)
      .catch((err) => setError(errorMessage(err, t('common.somethingWrong'))));
  }, [t, scope]);
  useEffect(reload, [reload]);

  return { products, error, reload };
}

const searchText = (p: Product) =>
  [p.name, p.origin, ...p.variants.flatMap((v) => [v.sku, v.barcode])].join(' ').toLowerCase();

/** Live products, or the archive (where they can be restored). */
function ProductsTab({ scope }: { scope: Scope }) {
  const { t } = useT();
  const { flash } = useUi();
  const { products, error, reload } = useProducts(scope);
  const [q, setQ] = useState('');
  const [category, setCategory] = useState('');
  const [editing, setEditing] = useState<Product | null>(null);
  const [creating, setCreating] = useState(false);
  const [restoring, setRestoring] = useState<string | null>(null);
  const archive = scope === 'archived';

  const rows = useMemo(() => {
    const term = q.toLowerCase().trim();
    return (products ?? []).filter((p) => (!category || p.category === category) && (!term || searchText(p).includes(term)));
  }, [products, q, category]);

  const restore = async (p: Product) => {
    setRestoring(p.id);
    try {
      const back = await ownerApi.restoreProduct(p.id);
      flash(t(back.active ? 'shop.restored' : 'shop.restoredHidden', { name: p.name }));
      reload();
    } catch (err) {
      flash(errorMessage(err, t('common.somethingWrong')));
    } finally {
      setRestoring(null);
    }
  };

  const closeEditor = () => {
    setCreating(false);
    setEditing(null);
  };

  return (
    <>
      <div className="ow-shop-toolbar">
        <input className="input" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('shop.search')} />
        <select className="input" value={category} onChange={(e) => setCategory(e.target.value)}>
          <option value="">{t('ownerMenu.allCategories')}</option>
          {PRODUCT_CATEGORIES.map((c) => (
            <option key={c} value={c}>
              {t(`pcat.${c}`)}
            </option>
          ))}
        </select>
        {!archive && (
          <button className="btn btn-primary" onClick={() => setCreating(true)}>
            <Plus /> {t('shop.newProduct')}
          </button>
        )}
      </div>

      {archive && <p className="ow-shop-note text-muted">{t('shop.archivedHint')}</p>}
      {error && <p className="ow-shop-error">{error}</p>}
      {!products && !error && <p className="ow-shop-loading text-muted">{t('common.loading')}</p>}
      {products && rows.length === 0 && <EmptyState archive={archive} filtered={products.length > 0} />}

      <div className="ow-menu-grid">
        {rows.map((p) => (
          <ProductCard
            key={p.id}
            product={p}
            restoring={restoring === p.id}
            onEdit={() => setEditing(p)}
            onRestore={() => restore(p)}
          />
        ))}
      </div>

      {(creating || editing) && <ProductEditorDialog product={editing} onSaved={reload} onClose={closeEditor} />}
    </>
  );
}

function EmptyState({ archive, filtered }: { archive: boolean; filtered: boolean }) {
  const { t } = useT();
  const title = filtered ? t('ownerMenu.nothing') : archive ? t('shop.archiveEmpty') : t('shop.empty');
  const hint = archive ? null : filtered ? t('ownerMenu.nothingHint') : t('shop.emptyHint');
  return (
    <div className="ow-shop-empty">
      <Package />
      <h3>{title}</h3>
      {hint && <p className="text-muted">{hint}</p>}
    </div>
  );
}

function ProductCard({
  product: p,
  restoring,
  onEdit,
  onRestore,
}: {
  product: Product;
  restoring: boolean;
  onEdit: () => void;
  onRestore: () => void;
}) {
  const { t } = useT();
  const enabled = p.variants.filter((v) => v.enabled);
  const fromPrice = Math.min(...(enabled.length ? enabled : p.variants).map((v) => v.price));
  const inStock = p.variants.reduce((a, v) => a + (v.stock?.free ?? 0), 0);
  const state = p.archived ? 'is-archived' : p.active ? '' : 'is-hidden';

  return (
    // An archived product is restored first, then edited.
    <article className={`ow-menu-card ow-product ${state}`} onClick={p.archived ? undefined : onEdit}>
      <div className="ow-product-thumb">
        {p.imageUrls[0] ? <img src={p.imageUrls[0]} alt={p.name} loading="lazy" /> : <ImageIcon />}
      </div>

      <div className="ow-product-head">
        <div>
          <h3>{p.name}</h3>
          <span className="tag tag-neutral">{t(`pcat.${p.category}`)}</span>
          {p.roast && <span className="tag tag-outline">{t(`roast.${p.roast}`)}</span>}
        </div>
        <div className="ow-product-price">{t('shop.from', { price: sum(fromPrice) })}</div>
      </div>

      {p.origin && <div className="text-muted ow-product-origin">{p.origin}</div>}
      <div className="text-muted ow-product-variants">{p.variants.map((v) => (v.enabled ? v.label : `(${v.label})`)).join(' · ')}</div>

      <div className="ow-product-foot">
        {p.archived ? (
          <>
            <span className="tag tag-neutral">{t('shop.archivedTag')}</span>
            {inStock > 0 && <span className="tag tag-outline">{t('shop.inStock', { n: inStock })}</span>}
            <button className="btn btn-secondary ow-product-restore" disabled={restoring} onClick={onRestore}>
              <ArrowCounterClockwise /> {t('shop.restore')}
            </button>
          </>
        ) : (
          <>
            <span className={`tag ${p.active ? 'tag-teal' : 'tag-danger'}`}>{p.active ? t('shop.active') : t('shop.inactive')}</span>
            <span className={`tag ${inStock === 0 ? 'tag-danger' : 'tag-outline'}`}>{t('shop.inStock', { n: inStock })}</span>
            <span className="text-muted ow-product-edit">{t('common.edit')}</span>
          </>
        )}
      </div>
    </article>
  );
}

// — Statistics —

/** Sales statistics across the chain, or for one branch (docs/shop-cost-and-reports.md). */
function StatsTab() {
  const { branches } = useOwner();
  const live = useMemo(() => branches.filter((b) => !b.archived).map(({ id, name }) => ({ id, name })), [branches]);
  return <StatsView load={ownerApi.shopStats} branches={live} />;
}
