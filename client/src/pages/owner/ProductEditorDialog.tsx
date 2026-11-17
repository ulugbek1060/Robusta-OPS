import { useRef, useState } from 'react';
import { X, Plus, TrashSimple, Image as ImageIcon, Star } from '@phosphor-icons/react';
import { ownerApi } from '../../lib/ownerApi';
import { errorMessage } from '../../lib/http';
import { useUi } from '../../state/UiContext';
import { useT } from '../../i18n/I18nContext';
import { ROAST_LEVELS } from '../../types/menuItem';
import {
  GRIND_IDS,
  PROCESS_METHODS,
  PRODUCT_CATEGORIES,
  type GrindId,
  type Product,
  type ProductCategory,
  type ProductPayload,
  type ProductVariant,
} from '../../types/product';

const MAX_PHOTOS = 5;

interface VariantRow {
  id?: string;
  label: string;
  weightG: string;
  price: string;
  cost: string;
  sku: string;
  barcode: string;
  enabled: boolean;
}

const blankVariant = (): VariantRow => ({ label: '', weightG: '', price: '', cost: '', sku: '', barcode: '', enabled: true });

/** Markup on cost, "+62%", while both are typed in. */
function markup(price: string, cost: string): string {
  const p = Number(price);
  const c = Number(cost);
  return p > 0 && c > 0 ? `${p >= c ? '+' : ''}${Math.round(((p - c) / c) * 100)}%` : '';
}

function rowOf(v: ProductVariant): VariantRow {
  return { id: v.id, label: v.label, weightG: v.weightG ? String(v.weightG) : '', price: String(v.price), cost: v.defaultCost ? String(v.defaultCost) : '', sku: v.sku, barcode: v.barcode, enabled: v.enabled };
}

const numOrNull = (s: string) => (s.trim() === '' ? null : Number(s));

/**
 * The owner's form for one shelf product (docs/products.md): photos, coffee
 * detail, the grinds on offer, variants with their prices and codes, and the
 * fiscal codes for receipts.
 */
export default function ProductEditorDialog({ product, onClose, onSaved }: { product: Product | null; onClose: () => void; onSaved: () => void }) {
  const { t } = useT();
  const { flash } = useUi();
  const fileInput = useRef<HTMLInputElement>(null);

  const [form, setForm] = useState({
    name: product?.name ?? '',
    category: (product?.category ?? 'beans') as ProductCategory,
    description: product?.description ?? '',
    origin: product?.origin ?? '',
    process: product?.process ?? '',
    roast: product?.roast ?? '',
    arabicaPercent: product?.arabicaPercent != null ? String(product.arabicaPercent) : '',
    scaScore: product?.scaScore != null ? String(product.scaScore) : '',
    tasteNotes: (product?.tasteNotes ?? []).join(', '),
    ikpuCode: product?.ikpuCode ?? '',
    packageCode: product?.packageCode ?? '',
    active: product?.active ?? true,
  });
  const [grinds, setGrinds] = useState<GrindId[]>(product?.grindOptions ?? []);
  const [variants, setVariants] = useState<VariantRow[]>(product?.variants.length ? product.variants.map(rowOf) : [blankVariant()]);
  // A saved product's photos change straight away; a new one's wait for its id.
  const [photos, setPhotos] = useState<string[]>(product?.imageUrls ?? []);
  const [pending, setPending] = useState<File[]>([]);
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  const set = <K extends keyof typeof form>(key: K, value: (typeof form)[K]) => setForm((f) => ({ ...f, [key]: value }));
  const setVariant = (i: number, patch: Partial<VariantRow>) => setVariants((rows) => rows.map((r, n) => (n === i ? { ...r, ...patch } : r)));
  const toggleGrind = (g: GrindId) => setGrinds((cur) => (cur.includes(g) ? cur.filter((x) => x !== g) : [...cur, g]));

  /* — photos — */
  const chooseFiles = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const files = [...(e.target.files ?? [])];
    if (fileInput.current) fileInput.current.value = '';
    if (files.some((f) => f.size > 2 * 1024 * 1024)) {
      setError(t('menuForm.tooBig'));
      return;
    }
    const room = MAX_PHOTOS - photos.length - pending.length;
    const take = files.slice(0, Math.max(0, room));
    setError('');
    if (!product) {
      setPending((p) => [...p, ...take]);
      return;
    }
    try {
      let latest: Product | null = null;
      for (const f of take) latest = await ownerApi.addProductImage(product.id, f);
      if (latest) setPhotos(latest.imageUrls);
      onSaved();
    } catch (err) {
      setError(errorMessage(err, t('common.somethingWrong')));
    }
  };

  const removePhoto = async (url: string) => {
    if (!product) return;
    try {
      const p = await ownerApi.removeProductImage(product.id, url);
      setPhotos(p.imageUrls);
      onSaved();
    } catch (err) {
      setError(errorMessage(err, t('common.somethingWrong')));
    }
  };

  const makeMain = async (url: string) => {
    if (!product) return;
    const next = [url, ...photos.filter((u) => u !== url)];
    setPhotos(next);
    await ownerApi.updateProduct(product.id, { imageUrls: next }).catch(() => undefined);
    onSaved();
  };

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    const rows = variants.filter((v) => v.label.trim() || v.price.trim());
    if (!form.name.trim() || rows.length === 0 || rows.some((v) => !v.label.trim() || !(Number(v.price) > 0))) {
      setError(t('pform.required'));
      return;
    }
    const payload: ProductPayload = {
      name: form.name.trim(),
      category: form.category,
      description: form.description.trim(),
      origin: form.origin.trim(),
      process: form.process as ProductPayload['process'],
      roast: form.roast as ProductPayload['roast'],
      arabicaPercent: numOrNull(form.arabicaPercent),
      scaScore: numOrNull(form.scaScore),
      tasteNotes: form.tasteNotes.split(',').map((s) => s.trim()).filter(Boolean),
      grindOptions: form.category === 'beans' ? grinds : [],
      variants: rows.map((v) => ({
        ...(v.id ? { id: v.id } : {}),
        label: v.label.trim(),
        weightG: v.weightG.trim() ? Number(v.weightG) : undefined,
        price: Number(v.price),
        defaultCost: v.cost.trim() ? Number(v.cost) : null,
        sku: v.sku.trim(),
        barcode: v.barcode.trim(),
        enabled: v.enabled,
      })),
      ikpuCode: form.ikpuCode.trim(),
      packageCode: form.packageCode.trim(),
      active: form.active,
    };
    setSaving(true);
    setError('');
    try {
      const saved = product ? await ownerApi.updateProduct(product.id, payload) : await ownerApi.createProduct(payload);
      for (const f of pending) await ownerApi.addProductImage(saved.id, f);
      onSaved();
      flash(t(product ? 'pform.saved' : 'pform.added', { name: saved.name }));
      onClose();
    } catch (err) {
      setError(errorMessage(err, t('menuForm.saveFailed')));
    } finally {
      setSaving(false);
    }
  };

  const archive = async () => {
    if (!product || !window.confirm(t('pform.archiveConfirm', { name: product.name }))) return;
    try {
      await ownerApi.archiveProduct(product.id);
      onSaved();
      flash(t('pform.archived', { name: product.name }));
      onClose();
    } catch (err) {
      setError(errorMessage(err, t('common.somethingWrong')));
    }
  };

  const shown = [...photos.map((url) => ({ url, saved: true })), ...pending.map((f) => ({ url: URL.createObjectURL(f), saved: false }))];
  const section = (label: string) => (
    <div className="text-muted" style={{ fontSize: 11, letterSpacing: '0.08em', textTransform: 'uppercase', marginTop: 4 }}>
      {label}
    </div>
  );

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <form className="dialog" onClick={(e) => e.stopPropagation()} onSubmit={submit} style={{ width: 'min(720px, 100%)' }}>
        <div style={{ display: 'flex', alignItems: 'baseline' }}>
          <h3 style={{ fontSize: 18, margin: 0 }}>{product ? t('common.editNamed', { name: product.name }) : t('shop.newProduct')}</h3>
          <button className="btn btn-ghost btn-icon" type="button" onClick={onClose} style={{ marginLeft: 'auto' }}>
            <X />
          </button>
        </div>

        {section(t('pform.photos'))}
        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
          {shown.map((p, i) => (
            <div key={p.url} style={{ position: 'relative', width: 76, height: 76, borderRadius: 'var(--radius-md)', overflow: 'hidden', background: 'var(--color-neutral-900)', outline: i === 0 ? '2px solid var(--color-accent)' : undefined }}>
              <img src={p.url} alt="" style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
              {p.saved && (
                <div style={{ position: 'absolute', inset: 'auto 0 0 0', display: 'flex', justifyContent: 'space-between', background: 'rgba(0,0,0,.45)' }}>
                  <button type="button" className="btn btn-ghost btn-icon" style={{ color: '#fff', height: 24 }} title={t('pform.makeMain')} onClick={() => makeMain(p.url)} disabled={i === 0}>
                    <Star weight={i === 0 ? 'fill' : 'regular'} />
                  </button>
                  <button type="button" className="btn btn-ghost btn-icon" style={{ color: '#fff', height: 24 }} title={t('common.remove')} onClick={() => removePhoto(p.url)}>
                    <TrashSimple />
                  </button>
                </div>
              )}
            </div>
          ))}
          {shown.length < MAX_PHOTOS && (
            <button type="button" className="btn btn-secondary" style={{ width: 76, height: 76, flexDirection: 'column', gap: 4 }} onClick={() => fileInput.current?.click()}>
              <ImageIcon style={{ fontSize: 20 }} />
              <span style={{ fontSize: 11 }}>{t('pform.addPhoto')}</span>
            </button>
          )}
          <input ref={fileInput} type="file" multiple accept="image/jpeg,image/png,image/webp" onChange={chooseFiles} style={{ display: 'none' }} />
        </div>
        <div className="text-muted" style={{ fontSize: 12 }}>
          {t('pform.photoHint')}
          {!product && pending.length > 0 ? ` ${t('menuForm.photoLater')}` : ''}
        </div>

        <div className="field">
          <label>{t('field.itemName')}</label>
          <input className="input" autoFocus value={form.name} onChange={(e) => set('name', e.target.value)} placeholder="Ethiopia Yirgacheffe" />
        </div>

        <div className="ow-form-row">
          <div className="field">
            <label>{t('field.category')}</label>
            <select className="input" value={form.category} onChange={(e) => set('category', e.target.value as ProductCategory)}>
              {PRODUCT_CATEGORIES.map((c) => (
                <option key={c} value={c}>
                  {t(`pcat.${c}`)}
                </option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>{t('field.origin')}</label>
            <input className="input" value={form.origin} onChange={(e) => set('origin', e.target.value)} placeholder="Ethiopia, Yirgacheffe" />
          </div>
        </div>

        <div className="field">
          <label>{t('field.description')}</label>
          <textarea className="input" value={form.description} onChange={(e) => set('description', e.target.value)} />
        </div>

        {section(t('menuForm.coffeeDetail'))}
        <div className="ow-form-row">
          <div className="field">
            <label>{t('field.roast')}</label>
            <select className="input" value={form.roast} onChange={(e) => set('roast', e.target.value as typeof form.roast)}>
              <option value="">{t('menuForm.notSet')}</option>
              {ROAST_LEVELS.map((r) => (
                <option key={r} value={r}>
                  {t(`roast.${r}`)}
                </option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>{t('pform.process')}</label>
            <select className="input" value={form.process} onChange={(e) => set('process', e.target.value as typeof form.process)}>
              <option value="">{t('menuForm.notSet')}</option>
              {PROCESS_METHODS.map((p) => (
                <option key={p} value={p}>
                  {t(`process.${p}`)}
                </option>
              ))}
            </select>
          </div>
        </div>
        <div className="ow-form-row">
          <div className="field">
            <label>{t('pform.arabica')}</label>
            <input className="input" type="number" min="0" max="100" value={form.arabicaPercent} onChange={(e) => set('arabicaPercent', e.target.value)} placeholder="100" />
          </div>
          <div className="field">
            <label>{t('pform.sca')}</label>
            <input className="input" type="number" min="0" max="100" step="0.25" value={form.scaScore} onChange={(e) => set('scaScore', e.target.value)} placeholder="85" />
          </div>
        </div>
        <div className="field">
          <label>{t('pform.notes')}</label>
          <input className="input" value={form.tasteNotes} onChange={(e) => set('tasteNotes', e.target.value)} placeholder={t('pform.notesHint')} />
        </div>

        {form.category === 'beans' && (
          <div className="field">
            <label>{t('pform.grinds')}</label>
            <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
              {GRIND_IDS.map((g) => (
                <button
                  key={g}
                  type="button"
                  className={`tag ${grinds.includes(g) ? 'tag-teal' : 'tag-neutral'}`}
                  style={{ border: 0, cursor: 'pointer' }}
                  onClick={() => toggleGrind(g)}
                  aria-pressed={grinds.includes(g)}
                >
                  {t(`grind.${g}`)}
                </button>
              ))}
            </div>
            <div className="text-muted" style={{ fontSize: 12, marginTop: 4 }}>
              {t('pform.grindsHint')}
            </div>
          </div>
        )}

        {section(t('pform.variants'))}
        <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
          {variants.map((v, i) => (
            <div key={v.id ?? `new-${i}`} className="sh-variant-row">
              <input className="input" value={v.label} onChange={(e) => setVariant(i, { label: e.target.value })} placeholder={t('pform.variantLabel')} aria-label={t('pform.variantLabel')} />
              <input className="input" type="number" min="1" value={v.weightG} onChange={(e) => setVariant(i, { weightG: e.target.value })} placeholder={t('pform.weight')} aria-label={t('pform.weight')} />
              <input className="input" type="number" min="0" step="500" value={v.price} onChange={(e) => setVariant(i, { price: e.target.value })} placeholder={t('field.price')} aria-label={t('field.price')} />
              <span style={{ position: 'relative' }}>
                <input
                  className="input"
                  type="number"
                  min="0"
                  step="500"
                  value={v.cost}
                  onChange={(e) => setVariant(i, { cost: e.target.value })}
                  placeholder={t('pform.cost')}
                  aria-label={t('pform.cost')}
                  title={t('pform.costHint')}
                />
                {markup(v.price, v.cost) && (
                  <span className="text-muted" style={{ position: 'absolute', right: 6, bottom: -14, fontSize: 10 }}>
                    {markup(v.price, v.cost)}
                  </span>
                )}
              </span>
              <input className="input" value={v.sku} onChange={(e) => setVariant(i, { sku: e.target.value })} placeholder={t('pform.sku')} aria-label={t('pform.sku')} />
              <input className="input" value={v.barcode} onChange={(e) => setVariant(i, { barcode: e.target.value })} placeholder={t('pform.barcode')} aria-label={t('pform.barcode')} />
              <label className="radio" title={t('pform.variantOn')}>
                <input type="checkbox" checked={v.enabled} onChange={(e) => setVariant(i, { enabled: e.target.checked })} />
                {t('pform.on')}
              </label>
              <button
                className="btn btn-ghost btn-icon"
                type="button"
                title={t('common.remove')}
                onClick={() => setVariants((rows) => rows.filter((_, n) => n !== i))}
                disabled={variants.length === 1}
              >
                <TrashSimple />
              </button>
            </div>
          ))}
        </div>
        <button className="btn btn-ghost" type="button" onClick={() => setVariants((rows) => [...rows, blankVariant()])} style={{ gap: 5, padding: '0 4px', alignSelf: 'flex-start' }}>
          <Plus /> {t('pform.addVariant')}
        </button>

        {section(t('pform.fiscal'))}
        <div className="ow-form-row">
          <div className="field">
            <label>{t('pform.ikpu')}</label>
            <input className="input" value={form.ikpuCode} onChange={(e) => set('ikpuCode', e.target.value)} placeholder="09011200001000000" />
          </div>
          <div className="field">
            <label>{t('pform.package')}</label>
            <input className="input" value={form.packageCode} onChange={(e) => set('packageCode', e.target.value)} />
          </div>
        </div>
        <div className="text-muted" style={{ fontSize: 12, marginTop: -4 }}>
          {t('pform.fiscalHint')}
        </div>

        <label className="radio">
          <input type="checkbox" checked={form.active} onChange={(e) => set('active', e.target.checked)} />
          {t('pform.active')}
        </label>

        {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}

        <div style={{ display: 'flex', gap: 8, marginTop: 4 }}>
          {product && (
            <button className="btn btn-danger" type="button" onClick={archive}>
              {t('pform.archive')}
            </button>
          )}
          <button className="btn btn-secondary" type="button" onClick={onClose} style={{ marginLeft: 'auto' }}>
            {t('common.cancel')}
          </button>
          <button className="btn btn-primary" type="submit" disabled={saving}>
            {saving ? t('common.saving') : product ? t('common.save') : t('shop.newProduct')}
          </button>
        </div>
      </form>
    </div>
  );
}
