import { useRef, useState } from 'react';
import { X, Plus, TrashSimple, Image as ImageIcon } from '@phosphor-icons/react';
import { useUi } from '../../state/UiContext';
import { useMenuOps } from './MenuOps';
import { MENU_CATEGORIES, ROAST_LEVELS, type Ingredient, type MenuItem, type RoastLevel } from '../../types/menuItem';
import { errorMessage } from '../../lib/http';
import { useT } from '../../i18n/I18nContext';
import { SizeEditor, defaultRow, sizeMissingPrice, sizePayload, sizeRowsOf, type SizeRow } from '../SizeEditor';

function numText(v: number | null | undefined): string {
  return typeof v === 'number' ? String(v) : '';
}

/** An empty box is sent as null, which clears the count on the server. */
function countOrNull(text: string): number | null {
  return text.trim() === '' ? null : Number(text);
}

/** Always leave one blank row to type into. */
function withBlankRow(rows: Ingredient[]): Ingredient[] {
  return [...rows, { name: '', amount: '' }];
}

/**
 * The full coffee record: photo, sizes, ingredients and coffee detail. Only
 * name, category and price are required — the rest is detail that can be
 * filled in whenever. The owner panel and the branch panel open this same
 * form; each provides its own API through <MenuOpsProvider>.
 */
export default function MenuItemEditorDialog({ item, onClose }: { item: MenuItem | null; onClose: () => void }) {
  const { scope, branches, createMenuItem, updateMenuItem, uploadMenuImage, removeMenuImage, afterSave } = useMenuOps();
  const { flash } = useUi();
  const { t } = useT();
  const fileInput = useRef<HTMLInputElement>(null);

  const [form, setForm] = useState({
    name: item?.name ?? '',
    category: item?.category ?? 'Coffee',
    price: item ? String(item.price) : '',
    description: item?.description ?? '',
    roast: (item?.roast ?? '') as RoastLevel | '',
    origin: item?.origin ?? '',
    caffeineMg: numText(item?.caffeineMg),
    calories: numText(item?.calories),
    prepMinutes: numText(item?.prepMinutes),
    available: item?.available ?? true,
    // Owner: '' = a chain item, or the one branch that sells it.
    branchId: item?.branchId ?? '',
  });
  const [rows, setRows] = useState<Ingredient[]>(withBlankRow(item?.ingredients ?? []));
  const [sizes, setSizes] = useState<SizeRow[]>(sizeRowsOf(item));
  // With a size on, the item's price is its default size's — the price box just mirrors it.
  const sizeDefault = defaultRow(sizes);
  /** Chosen but not yet uploaded — a new item has no id to attach it to yet. */
  const [pending, setPending] = useState<File | null>(null);
  const [preview, setPreview] = useState<string>('');
  const [savedImage, setSavedImage] = useState(item?.imageUrl ?? '');
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  const set = <K extends keyof typeof form>(key: K, value: (typeof form)[K]) => setForm((f) => ({ ...f, [key]: value }));
  const text = (key: 'name' | 'price' | 'description' | 'origin' | 'caffeineMg' | 'calories' | 'prepMinutes') =>
    (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement>) => set(key, e.target.value);

  /* — ingredients — */
  const setRow = (i: number, patch: Partial<Ingredient>) =>
    setRows((prev) => {
      const next = prev.map((r, n) => (n === i ? { ...r, ...patch } : r));
      // Typing in the last row grows the list, so there is always a spare.
      return i === next.length - 1 && (next[i].name || next[i].amount) ? withBlankRow(next) : next;
    });
  const addRow = () => setRows((prev) => withBlankRow(prev));
  const dropRow = (i: number) => setRows((prev) => (prev.length === 1 ? prev : prev.filter((_, n) => n !== i)));

  /* — photo — */
  const chooseFile = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    if (file.size > 2 * 1024 * 1024) {
      setError(t('menuForm.tooBig'));
      return;
    }
    setError('');
    setPending(file);
    setPreview(URL.createObjectURL(file));
  };

  const clearPhoto = async () => {
    setPending(null);
    setPreview('');
    if (fileInput.current) fileInput.current.value = '';
    if (item && savedImage) {
      await removeMenuImage(item.id);
      await afterSave?.();
      setSavedImage('');
      flash(t('menuForm.photoRemoved'));
    }
  };

  const shown = preview || savedImage;

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    const missing = sizeMissingPrice(sizes);
    if (missing) {
      setError(t('sizes.priceRequired', { size: missing.id.toUpperCase() }));
      return;
    }
    const price = Number(sizeDefault ? sizeDefault.price : form.price);
    if (!form.name.trim() || !Number.isFinite(price) || price <= 0) {
      setError(t('menuForm.required'));
      return;
    }
    setSaving(true);
    setError('');
    try {
      const payload = {
        name: form.name.trim(),
        category: form.category,
        price,
        sizes: sizePayload(sizes),
        description: form.description.trim(),
        roast: form.roast,
        origin: form.origin.trim(),
        caffeineMg: countOrNull(form.caffeineMg),
        calories: countOrNull(form.calories),
        prepMinutes: countOrNull(form.prepMinutes),
        ingredients: rows.map((r) => ({ name: r.name.trim(), amount: r.amount.trim() })).filter((r) => r.name),
        available: form.available,
        // The branch panel's items are always its own; the server sets that.
        ...(scope === 'owner' ? { branchId: form.branchId || null } : {}),
      };

      // The photo needs an id to attach to, so a new item is saved first.
      const saved = item ? await updateMenuItem(item.id, payload) : await createMenuItem(payload);
      if (pending) await uploadMenuImage(saved.id, pending);
      await afterSave?.();

      const chainWide = scope === 'owner' && !form.branchId;
      flash(
        chainWide
          ? t(item ? 'menuForm.updatedEverywhere' : 'menuForm.addedEverywhere', { name: payload.name })
          : t(item ? 'menuForm.updatedHere' : 'menuForm.addedHere', { name: payload.name })
      );
      onClose();
    } catch (err) {
      setError(errorMessage(err, t('menuForm.saveFailed')));
    } finally {
      setSaving(false);
    }
  };

  const isDrink = form.category === 'Coffee' || form.category === 'Tea';

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <form className="dialog" onClick={(e) => e.stopPropagation()} onSubmit={submit}>
        <div style={{ display: 'flex', alignItems: 'baseline' }}>
          <h3 style={{ fontSize: 18, margin: 0 }}>{item ? t('common.editNamed', { name: item.name }) : t('common.newMenuItem')}</h3>
          <button className="btn btn-ghost btn-icon" type="button" onClick={onClose} style={{ marginLeft: 'auto' }}>
            <X />
          </button>
        </div>

        {/* photo */}
        <div style={{ display: 'flex', gap: 12, alignItems: 'center' }}>
          <div
            style={{
              width: 76,
              height: 76,
              flexShrink: 0,
              borderRadius: 'var(--radius-md)',
              background: 'var(--color-neutral-900)',
              display: 'grid',
              placeItems: 'center',
              overflow: 'hidden',
            }}
          >
            {shown ? (
              <img src={shown} alt="" style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
            ) : (
              <ImageIcon style={{ fontSize: 22, opacity: 0.45 }} />
            )}
          </div>
          <div style={{ minWidth: 0 }}>
            <input ref={fileInput} type="file" accept="image/jpeg,image/png,image/webp" onChange={chooseFile} style={{ display: 'none' }} />
            <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
              <button className="btn btn-secondary" type="button" onClick={() => fileInput.current?.click()}>
                {shown ? t('menuForm.replacePhoto') : t('menuForm.choosePhoto')}
              </button>
              {shown && (
                <button className="btn btn-ghost" type="button" onClick={clearPhoto}>
                  {t('common.remove')}
                </button>
              )}
            </div>
            <div className="text-muted" style={{ fontSize: 12, marginTop: 4 }}>
              {t('menuForm.photoHint')}
              {!item && pending ? ` ${t('menuForm.photoLater')}` : ''}
            </div>
          </div>
        </div>

        <div className="field">
          <label>{t('field.itemName')}</label>
          <input className="input" autoFocus value={form.name} onChange={text('name')} placeholder="Honey Oat Latte" />
        </div>

        <div className="ow-form-row">
          <div className="field">
            <label>{t('field.category')}</label>
            <select className="input" value={form.category} onChange={(e) => set('category', e.target.value as MenuItem['category'])}>
              {MENU_CATEGORIES.map((c) => (
                <option key={c} value={c}>
                  {t(`category.${c}`)}
                </option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>{t('field.price')}</label>
            <input
              className="input"
              type="number"
              step="500"
              min="0"
              value={sizeDefault ? sizeDefault.price : form.price}
              onChange={text('price')}
              placeholder="25000"
              disabled={!!sizeDefault}
              title={sizeDefault ? t('sizes.priceFromSize', { size: sizeDefault.id.toUpperCase() }) : undefined}
            />
          </div>
        </div>

        <SizeEditor rows={sizes} onChange={setSizes} />

        {scope === 'owner' && branches && branches.length > 0 && (
          <div className="field">
            <label>{t('menuForm.soldAt')}</label>
            <select className="input" value={form.branchId} onChange={(e) => set('branchId', e.target.value)}>
              <option value="">{t('menuForm.allBranches')}</option>
              {branches.map((b) => (
                <option key={b.id} value={b.id}>
                  {b.name}
                </option>
              ))}
            </select>
            <div className="text-muted" style={{ fontSize: 12, marginTop: 4 }}>
              {t('menuForm.soldAtHint')}
            </div>
          </div>
        )}

        <div className="field">
          <label>{t('field.description')}</label>
          <textarea className="input" value={form.description} onChange={text('description')} placeholder={t('menuForm.descPlaceholder')} />
        </div>

        {/* ingredients — one row per line, add as many as needed */}
        <div>
          <div className="text-muted" style={{ fontSize: 11, letterSpacing: '0.08em', textTransform: 'uppercase', marginBottom: 6 }}>
            {t('menuForm.ingredients')}
          </div>
          <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
            {rows.map((row, i) => (
              <div key={i} className="ow-ing-row">
                <input
                  className="input"
                  value={row.name}
                  onChange={(e) => setRow(i, { name: e.target.value })}
                  placeholder={i === 0 ? t('menuForm.ingPlaceholder') : t('menuForm.ingredient')}
                />
                <input className="input" value={row.amount} onChange={(e) => setRow(i, { amount: e.target.value })} placeholder="180 ml" />
                <button
                  className="btn btn-ghost btn-icon"
                  type="button"
                  onClick={() => dropRow(i)}
                  title={t('menuForm.removeIngredient')}
                  disabled={rows.length === 1}
                >
                  <TrashSimple />
                </button>
              </div>
            ))}
          </div>
          <button className="btn btn-ghost" type="button" onClick={addRow} style={{ gap: 5, marginTop: 6, padding: '0 4px' }}>
            <Plus /> {t('menuForm.addIngredient')}
          </button>
        </div>

        <div className="text-muted" style={{ fontSize: 11, letterSpacing: '0.08em', textTransform: 'uppercase', marginTop: 4 }}>
          {t('menuForm.coffeeDetail')}
        </div>

        <div className="ow-form-row">
          <div className="field">
            <label>{t('field.roast')}</label>
            <select className="input" value={form.roast} onChange={(e) => set('roast', e.target.value as RoastLevel | '')} disabled={!isDrink}>
              <option value="">{isDrink ? t('menuForm.notSet') : t('menuForm.notApplicable')}</option>
              {ROAST_LEVELS.map((r) => (
                <option key={r} value={r}>
                  {t(`roast.${r}`)}
                </option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>{t('field.origin')}</label>
            <input className="input" value={form.origin} onChange={text('origin')} placeholder="Ethiopia, Yirgacheffe" />
          </div>
        </div>

        <div className="ow-form-row-3">
          <div className="field">
            <label>{t('menuForm.caffeineMg')}</label>
            <input className="input" type="number" min="0" value={form.caffeineMg} onChange={text('caffeineMg')} placeholder="128" />
          </div>
          <div className="field">
            <label>{t('field.calories')}</label>
            <input className="input" type="number" min="0" value={form.calories} onChange={text('calories')} placeholder="220" />
          </div>
          <div className="field">
            <label>{t('menuForm.prepMin')}</label>
            <input className="input" type="number" min="0" value={form.prepMinutes} onChange={text('prepMinutes')} placeholder="4" />
          </div>
        </div>

        <label className="radio">
          <input type="checkbox" checked={form.available} onChange={(e) => set('available', e.target.checked)} />
          {t('menu.activeCheckbox')}
        </label>

        {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}

        <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 4 }}>
          <button className="btn btn-secondary" type="button" onClick={onClose}>
            {t('common.cancel')}
          </button>
          <button className="btn btn-primary" type="submit" disabled={saving}>
            {saving ? t('common.saving') : item ? t('common.save') : t('common.addItem')}
          </button>
        </div>
      </form>
    </div>
  );
}
