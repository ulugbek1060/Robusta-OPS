import { useEffect, useMemo, useState } from 'react';
import { Plus, Storefront, Fire, Drop, Clock, Coffee, Image as ImageIcon, ListDashes } from '@phosphor-icons/react';
import { useMenuOps } from './MenuOps';
import { priceText } from '../SizeEditor';
import { MENU_CATEGORIES, SIZE_LABELS, enabledSizes, listedHere, soldHere, type MenuItem } from '../../types/menuItem';
import MenuItemEditorDialog from './MenuItemEditorDialog';
import MenuItemDetail from './MenuItemDetail';
import { useT } from '../../i18n/I18nContext';

type StatusFilter = '' | 'active' | 'inactive';

/** '' all, 'chain' chain items, 'own' this branch's (branch panel), or a branch id (owner). */
type SourceFilter = string;

/** One detail chip, hidden when the value was never recorded. */
function Chip({ icon, value }: { icon: React.ReactNode; value: string | null }) {
  if (!value) return null;
  return (
    <span className="ow-mi-chip">
      {icon}
      {value}
    </span>
  );
}

/**
 * The menu page — the same in the owner panel and in each branch's panel:
 * cards, a detail panel, the full editor, and an Active / Inactive filter.
 * An inactive item (`available: false`) is hidden in the customer app.
 */
export default function MenuCatalog() {
  const { menu, loading, scope, branchCount, branches } = useMenuOps();
  const { t } = useT();
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [editing, setEditing] = useState<MenuItem | null>(null);
  const [creating, setCreating] = useState(false);
  const [category, setCategory] = useState('');
  const [q, setQ] = useState('');
  const [status, setStatus] = useState<StatusFilter>('');
  const [source, setSource] = useState<SourceFilter>('');

  const branchName = (id: string) => branches?.find((b) => b.id === id)?.name ?? id;
  const matchesSource = (m: MenuItem) => {
    if (!source) return true;
    if (source === 'chain') return !m.branchId;
    if (source === 'own') return !!m.branchId;
    return m.branchId === source;
  };
  // Owner: the branches that have items of their own.
  const ownerSources = useMemo(
    () => (scope === 'owner' ? [...new Set(menu.map((m) => m.branchId).filter((b): b is string => !!b))] : []),
    [menu, scope]
  );
  const showSource = scope === 'branch' || ownerSources.length > 0;

  const live = useMemo(() => menu.filter((m) => !m.archived), [menu]);
  const activeCount = live.filter((m) => m.available).length;

  const rows = useMemo(() => {
    const term = q.toLowerCase().trim();
    return live
      .filter((m) => !category || m.category === category)
      .filter((m) => !status || (status === 'active') === m.available)
      .filter(matchesSource)
      .filter((m) => !term || `${m.name} ${m.category} ${m.origin ?? ''}`.toLowerCase().includes(term));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [live, category, status, source, q]);

  // Read from the live list, so an edit or a new photo shows up immediately.
  const selected = selectedId ? menu.find((m) => m.id === selectedId) ?? null : null;

  // On narrow screens the detail is a sheet over the list; Escape closes it either way.
  useEffect(() => {
    if (!selectedId) return;
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && !editing && !creating && setSelectedId(null);
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [selectedId, editing, creating]);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      {/* The whole point of this screen: one catalogue, every filial. */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          gap: 9,
          padding: '10px 14px',
          borderRadius: 'var(--radius-md)',
          background: 'var(--color-accent-100)',
          color: 'var(--color-accent-400)',
          fontSize: 13,
        }}
      >
        <Storefront weight="fill" style={{ flexShrink: 0 }} />
        <span>
          {scope === 'branch' ? (
            t('menu.branchBanner')
          ) : (
            <>
              {t('ownerMenu.bannerPre')} <strong>{t('ownerMenu.bannerStrong', { n: branchCount })}</strong> {t('ownerMenu.bannerPost')}
            </>
          )}
        </span>
      </div>

      <div className="ow-mi-toolbar">
        <input className="input ow-mi-search" type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('ownerMenu.search')} />
        <select className="input" value={category} onChange={(e) => setCategory(e.target.value)}>
          <option value="">{t('ownerMenu.allCategories')}</option>
          {MENU_CATEGORIES.map((c) => (
            <option key={c} value={c}>
              {t(`category.${c}`)}
            </option>
          ))}
        </select>
        {showSource && (
          <select className="input" value={source} onChange={(e) => setSource(e.target.value)} aria-label={t('menu.sourceFilter')}>
            <option value="">{t('menu.sourceAll')}</option>
            <option value="chain">{t('menu.sourceChain')}</option>
            {scope === 'branch' ? (
              <option value="own">{t('menu.sourceOwn')}</option>
            ) : (
              ownerSources.map((id) => (
                <option key={id} value={id}>
                  {t('menu.sourceBranch', { name: branchName(id) })}
                </option>
              ))
            )}
          </select>
        )}
        <div className="ow-mi-status" role="group" aria-label={t('menu.statusFilter')}>
          {(
            [
              ['', t('menu.filterAll', { n: live.length })],
              ['active', t('menu.filterActive', { n: activeCount })],
              ['inactive', t('menu.filterInactive', { n: live.length - activeCount })],
            ] as const
          ).map(([value, label]) => (
            <button
              key={value || 'all'}
              className={`tag ${status === value ? (value === 'inactive' ? 'tag-danger' : 'tag-teal') : 'tag-neutral'}`}
              aria-pressed={status === value}
              onClick={() => setStatus(value)}
            >
              {label}
            </button>
          ))}
        </div>
        <button className="btn btn-primary ow-mi-add" onClick={() => setCreating(true)}>
          <Plus /> {t('common.newItem')}
        </button>
      </div>

      {loading && menu.length === 0 && (
        <div className="text-muted" style={{ padding: '40px 0', textAlign: 'center' }}>
          {t('common.loading')}
        </div>
      )}

      {!loading && rows.length === 0 && (
        <div className="surface" style={{ padding: 32, textAlign: 'center' }}>
          <h3 style={{ fontSize: 18, margin: '0 0 6px' }}>{menu.length === 0 ? t('ownerMenu.empty') : t('ownerMenu.nothing')}</h3>
          <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
            {menu.length === 0 ? t('ownerMenu.emptyHint') : t('ownerMenu.nothingHint')}
          </p>
        </div>
      )}

      <div className="ow-menu-layout">
        {/* Cards rather than a table, so this reads the same on a phone. */}
        <div className="ow-menu-grid">
          {rows.map((item) => {
            const count = item.ingredients?.length ?? 0;
            return (
              <article
                key={item.id}
                role="button"
                tabIndex={0}
                aria-pressed={item.id === selectedId}
                onClick={() => setSelectedId(item.id)}
                onKeyDown={(e) => (e.key === 'Enter' || e.key === ' ') && (e.preventDefault(), setSelectedId(item.id))}
                className={`ow-menu-card ow-mi${item.id === selectedId ? ' is-selected' : ''}${item.available ? '' : ' is-off'}`}
              >
                <div className="ow-mi-photo">
                  {item.imageUrl ? <img src={item.imageUrl} alt="" loading="lazy" /> : <ImageIcon aria-hidden />}
                </div>

                <div className="ow-mi-body">
                  <div className="ow-mi-head">
                    <h3 className="ow-mi-name">{item.name}</h3>
                    <div className="ow-mi-price">
                      {listedHere(item) ? priceText(soldHere(item)) : <span className="tag tag-neutral">{t('branchMenu.notSoldHere')}</span>}
                    </div>
                  </div>

                  <div className="ow-mi-tags">
                    <span className="tag tag-neutral">{t(`category.${item.category}`)}</span>
                    {enabledSizes(item).length > 0 && (
                      <span className="tag tag-outline" title={t('sizes.title')}>
                        {enabledSizes(item).map((s) => SIZE_LABELS[s.id]).join(' · ')}
                      </span>
                    )}
                  </div>

                  {item.description && <p className="ow-mi-desc text-muted fs-13">{item.description}</p>}

                  <div className="ow-mi-chips text-muted fs-12">
                    <Chip icon={<Coffee />} value={item.roast ? t(`roast.${item.roast}`) : null} />
                    <Chip icon={<Fire />} value={typeof item.caffeineMg === 'number' ? t('unit.mg', { n: item.caffeineMg }) : null} />
                    <Chip icon={<Drop />} value={typeof item.calories === 'number' ? t('unit.kcal', { n: item.calories }) : null} />
                    <Chip icon={<Clock />} value={typeof item.prepMinutes === 'number' ? t('unit.min', { n: item.prepMinutes }) : null} />
                    <Chip icon={<ListDashes />} value={count > 0 ? t('ownerMenu.ingredients', { n: count }) : null} />
                  </div>

                  <div className="ow-mi-foot">
                    <span className={`tag ${item.available ? 'tag-teal' : 'tag-danger'}`}>{item.available ? t('menu.active') : t('menu.inactive')}</span>
                    {/* Whose item: the branch panel tells chain from its own; the owner sees which branch owns one. */}
                    {scope === 'branch' ? (
                      <span className="tag tag-outline">{item.branchId ? t('menu.ownTag') : t('menu.chainTag')}</span>
                    ) : (
                      item.branchId && (
                        <span className="tag tag-outline ow-mi-branch">
                          <Storefront /> {branchName(item.branchId)}
                        </span>
                      )
                    )}
                    <span className="ow-mi-more text-muted fs-12">{t('ownerMenu.viewDetails')}</span>
                  </div>
                </div>
              </article>
            );
          })}
        </div>

        {selected && <div className="ow-mi-backdrop" onClick={() => setSelectedId(null)} aria-hidden />}
        {selected && (
          <MenuItemDetail
            key={selected.id}
            item={selected}
            onClose={() => setSelectedId(null)}
            onEdit={(it) => setEditing(it)}
          />
        )}
      </div>

      {(creating || editing) && <MenuItemEditorDialog item={editing} onClose={() => { setCreating(false); setEditing(null); }} />}
    </div>
  );
}
