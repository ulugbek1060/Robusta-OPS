import { useEffect, useState } from 'react';
import { X, PencilSimple, TrashSimple, Image as ImageIcon, Storefront } from '@phosphor-icons/react';
import { useMenuOps } from './MenuOps';
import { useUi } from '../../state/UiContext';
import { canEdit, soldHere, type MenuItem, type SizeId } from '../../types/menuItem';
import { SizeToggles, priceText } from '../SizeEditor';
import { errorMessage } from '../../lib/http';
import { ownerApi } from '../../lib/ownerApi';
import { sum } from '../../lib/format';
import type { ItemAtBranch } from '../../types/branchMenu';
import { useT } from '../../i18n/I18nContext';

function Row({ label, value }: { label: string; value: string | null }) {
  if (!value) return null;
  return (
    <div style={{ display: 'flex', justifyContent: 'space-between', gap: 12, fontSize: 13 }}>
      <span className="text-muted">{label}</span>
      <span style={{ textAlign: 'right' }}>{value}</span>
    </div>
  );
}

/** The item's full record, opened by clicking its card. */
export default function MenuItemDetail({
  item,
  onClose,
  onEdit,
}: {
  item: MenuItem;
  onClose: () => void;
  onEdit: (item: MenuItem) => void;
}) {
  const { scope, branchCount, branches, updateMenuItem, deleteMenuItem, setSizeEnabled, afterSave } = useMenuOps();
  const { flash } = useUi();
  const { t } = useT();
  const [confirming, setConfirming] = useState(false);
  const [busy, setBusy] = useState(false);

  const toggle = async () => {
    setBusy(true);
    try {
      await updateMenuItem(item.id, { available: !item.available });
      await afterSave?.();
      flash(item.available ? t('menu.deactivated', { name: item.name }) : t('menu.activated', { name: item.name }));
    } catch (err) {
      flash(errorMessage(err, t('common.somethingWrong')));
    } finally {
      setBusy(false);
    }
  };

  const toggleSize = async (sizeId: SizeId, enabled: boolean) => {
    setBusy(true);
    try {
      await setSizeEnabled(item.id, sizeId, enabled);
      await afterSave?.();
    } catch (err) {
      flash(errorMessage(err, t('common.somethingWrong')));
    } finally {
      setBusy(false);
    }
  };

  const remove = async () => {
    await deleteMenuItem(item.id);
    await afterSave?.();
    setConfirming(false);
    flash(t('menu.removed', { name: item.name }));
    onClose();
  };

  const ingredients = item.ingredients ?? [];
  const editable = canEdit(item);
  // A chain item in the branch panel: on/off here only, and not while the owner has it off chain-wide.
  const chainHere = scope === 'branch' && !item.branchId;
  const chainOff = chainHere && item.chainAvailable === false;
  const ownerBranch = scope === 'owner' && item.branchId ? branches?.find((b) => b.id === item.branchId)?.name ?? item.branchId : null;

  return (
    <aside className="ow-detail">
      <div style={{ display: 'flex', alignItems: 'flex-start', gap: 10, marginBottom: 14 }}>
        <div style={{ minWidth: 0 }}>
          <div className="text-muted" style={{ fontSize: 11, letterSpacing: '0.09em', textTransform: 'uppercase' }}>
            {t('menuDetail.kicker')}
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 19 }}>{item.name}</div>
        </div>
        <button className="btn btn-ghost btn-icon" onClick={onClose} style={{ marginLeft: 'auto' }} title={t('common.close')}>
          <X />
        </button>
      </div>

      <div
        style={{
          height: 168,
          borderRadius: 'var(--radius-md)',
          background: 'var(--color-neutral-900)',
          display: 'grid',
          placeItems: 'center',
          overflow: 'hidden',
          marginBottom: 16,
        }}
      >
        {item.imageUrl ? (
          <img src={item.imageUrl} alt={item.name} style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
        ) : (
          <div className="text-muted" style={{ display: 'grid', justifyItems: 'center', gap: 6, fontSize: 12 }}>
            <ImageIcon style={{ fontSize: 26, opacity: 0.5 }} />
            {t('menuDetail.noPhoto')}
          </div>
        )}
      </div>

      <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 14, flexWrap: 'wrap' }}>
        <span style={{ fontFamily: 'var(--font-heading)', fontSize: priceText(soldHere(item)).includes('·') ? 15 : 22 }}>{priceText(soldHere(item))}</span>
        <span className="tag tag-neutral">{t(`category.${item.category}`)}</span>
        <span className={`tag ${item.available ? 'tag-teal' : 'tag-danger'}`}>{item.available ? t('menu.active') : t('menu.inactive')}</span>
      </div>

      {chainHere && (
        <div className="text-muted" style={{ fontSize: 12, marginBottom: 12, padding: '8px 10px', borderRadius: 'var(--radius-sm)', background: 'var(--color-neutral-900)' }}>
          {t('menu.chainReadonly')}
        </div>
      )}
      {ownerBranch && (
        <div style={{ display: 'flex', alignItems: 'center', gap: 6, fontSize: 13, marginBottom: 12 }}>
          <Storefront style={{ flexShrink: 0 }} /> {t('menu.onlyAt', { name: ownerBranch })}
        </div>
      )}

      {/* Active / inactive: an inactive item is hidden in the customer app. */}
      <label className="radio" style={{ marginBottom: 6 }}>
        <input type="checkbox" checked={item.available} onChange={toggle} disabled={busy || chainOff} />
        {chainHere ? t('menu.activeHere') : t('menu.activeToggle')}
      </label>
      <div className="text-muted" style={{ fontSize: 12, marginBottom: 14 }}>
        {chainOff ? t('menu.chainOff') : item.available ? t('menu.activeHint') : t('menu.inactiveHint')}
      </div>

      <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 14 }}>
        <span className="text-muted" style={{ fontSize: 12 }}>
          {t('sizes.title')}
        </span>
        {/* In the branch panel, the sizes as sold here. */}
        <SizeToggles item={scope === 'branch' ? soldHere(item) : item} onToggle={(sizeId, on) => void toggleSize(sizeId, on)} busy={busy} />
      </div>

      {item.description && (
        <p style={{ fontSize: 13, margin: '0 0 16px' }}>{item.description}</p>
      )}

      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15, marginBottom: 8 }}>{t('menuDetail.details')}</div>
      <div style={{ display: 'grid', gap: 7, marginBottom: 18 }}>
        <Row label={t('field.roast')} value={item.roast ? t(`roast.${item.roast}`) : null} />
        <Row label={t('field.origin')} value={item.origin || null} />
        <Row label={t('field.caffeine')} value={typeof item.caffeineMg === 'number' ? t('unit.mg', { n: item.caffeineMg }) : null} />
        <Row label={t('field.calories')} value={typeof item.calories === 'number' ? t('unit.kcal', { n: item.calories }) : null} />
        <Row label={t('field.prep')} value={typeof item.prepMinutes === 'number' ? t('unit.min', { n: item.prepMinutes }) : null} />
        {!item.roast && !item.origin && item.caffeineMg == null && item.calories == null && item.prepMinutes == null && (
          <div className="text-muted" style={{ fontSize: 13 }}>
            {t('menuDetail.nothing')}
          </div>
        )}
      </div>

      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15, marginBottom: 8 }}>
        {t('menuForm.ingredients')} {ingredients.length > 0 && <span className="text-muted" style={{ fontSize: 13 }}>({ingredients.length})</span>}
      </div>
      <div style={{ display: 'grid', gap: 6, marginBottom: 18 }}>
        {ingredients.map((ing, i) => (
          <div key={`${ing.name}-${i}`} style={{ display: 'flex', justifyContent: 'space-between', gap: 12, fontSize: 13 }}>
            <span>{ing.name}</span>
            {ing.amount && <span className="text-muted" style={{ whiteSpace: 'nowrap' }}>{ing.amount}</span>}
          </div>
        ))}
        {ingredients.length === 0 && (
          <div className="text-muted" style={{ fontSize: 13 }}>
            {t('menuDetail.noIngredients')}
          </div>
        )}
      </div>

      {scope === 'owner' && <AtBranches item={item} fallbackCount={branchCount} />}

      {editable && (
        <div style={{ display: 'flex', gap: 8 }}>
          <button className="btn btn-primary" onClick={() => onEdit(item)} style={{ gap: 5 }}>
            <PencilSimple /> {t('common.edit')}
          </button>
          <button className="btn btn-ghost" onClick={() => setConfirming(true)} style={{ gap: 5, marginLeft: 'auto' }}>
            <TrashSimple /> {t('common.remove')}
          </button>
        </div>
      )}

      {confirming && (
        <div className="dialog-backdrop" onClick={() => setConfirming(false)}>
          <div className="dialog" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ fontSize: 19, margin: 0 }}>{t('common.removeNamed', { name: item.name })}</h3>
            <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
              {t('menuDetail.confirmBody')}
            </p>
            <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 4 }}>
              <button className="btn btn-secondary" onClick={() => setConfirming(false)}>
                {t('common.cancel')}
              </button>
              <button className="btn btn-primary" onClick={remove}>
                {t('common.remove')}
              </button>
            </div>
          </div>
        </div>
      )}
    </aside>
  );
}

/** Where the item is sold and at what price — one row per branch. */
function AtBranches({ item, fallbackCount }: { item: MenuItem; fallbackCount: number }) {
  const { t } = useT();
  const [rows, setRows] = useState<ItemAtBranch[] | null>(null);

  // Reloaded whenever the item changes, since chain prices feed every branch.
  useEffect(() => {
    let live = true;
    ownerApi
      .itemAtBranches(item.id)
      .then((r) => live && setRows(r))
      .catch(() => live && setRows(null));
    return () => {
      live = false;
    };
  }, [item]);

  const priceOf = (r: ItemAtBranch) =>
    r.effective.sizes.length > 0 ? r.effective.sizes.map((s) => `${s.label} ${sum(s.price)}`).join(' · ') : sum(r.effective.price);

  return (
    <div style={{ marginBottom: 16 }}>
      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15, marginBottom: 8, display: 'flex', alignItems: 'center', gap: 6 }}>
        <Storefront style={{ flexShrink: 0 }} /> {t('menuDetail.branches')}
      </div>
      {!rows ? (
        <div className="text-muted" style={{ fontSize: 12 }}>
          {t('menuDetail.servedAt', { n: fallbackCount })}
        </div>
      ) : (
        <div style={{ display: 'grid', gap: 6 }}>
          {rows.map((r) => (
            <div key={r.branchId} style={{ display: 'flex', justifyContent: 'space-between', gap: 12, fontSize: 13, alignItems: 'baseline' }}>
              <span>{r.branchName}</span>
              <span style={{ textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>
                {!r.effective.listed ? (
                  <span className="text-muted">{t('branchMenu.notSoldHere')}</span>
                ) : (
                  <>
                    {priceOf(r)}
                    {r.overridden && (
                      <span className="tag tag-teal" style={{ marginLeft: 6, fontSize: 10 }}>
                        {t('menuDetail.ownPrice')}
                      </span>
                    )}
                  </>
                )}
              </span>
            </div>
          ))}
          <div className="text-muted" style={{ fontSize: 12 }}>
            {t('menuDetail.branchesHint')}
          </div>
        </div>
      )}
    </div>
  );
}
