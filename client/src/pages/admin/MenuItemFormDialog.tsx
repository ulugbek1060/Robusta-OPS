import { useState } from 'react';
import { X } from '@phosphor-icons/react';
import { MENU_CATEGORIES, type MenuItem } from '../../types/menuItem';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { api } from '../../lib/api';
import { errorMessage } from '../../lib/http';
import { useT } from '../../i18n/I18nContext';
import { SizeEditor, defaultRow, sizeMissingPrice, sizePayload, sizeRowsOf, type SizeRow } from '../../components/SizeEditor';

export default function MenuItemFormDialog({ item, onClose }: { item: MenuItem | null; onClose: () => void }) {
  const { refreshMenu } = useAdmin();
  const { flash } = useUi();
  const { t } = useT();
  const [name, setName] = useState(item?.name || '');
  const [category, setCategory] = useState(item?.category || 'Coffee');
  const [price, setPrice] = useState(item ? String(item.price) : '');
  const [description, setDescription] = useState(item?.description || '');
  const [available, setAvailable] = useState(item?.available ?? true);
  const [sizes, setSizes] = useState<SizeRow[]>(sizeRowsOf(item));
  // With a size on, the item's price is its default size's.
  const sizeDefault = defaultRow(sizes);
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  const submit = async () => {
    const missing = sizeMissingPrice(sizes);
    if (missing) {
      setError(t('sizes.priceRequired', { size: missing.id.toUpperCase() }));
      return;
    }
    const priceNum = Number(sizeDefault ? sizeDefault.price : price);
    if (!name.trim() || !Number.isFinite(priceNum) || priceNum <= 0) {
      setError(t('menuForm.required'));
      return;
    }
    setSaving(true);
    setError('');
    try {
      const patch = { name: name.trim(), category, price: priceNum, sizes: sizePayload(sizes), description: description.trim(), available };
      if (item) await api.updateMenuItem(item.id, patch);
      else await api.createMenuItem(patch);
      await refreshMenu();
      flash(item ? t('menuForm.updated') : t('menuForm.added'));
      onClose();
    } catch (err) {
      setError(errorMessage(err, t('menuForm.saveFailed')));
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <div className="dialog" onClick={(e) => e.stopPropagation()}>
        <div style={{ display: 'flex', alignItems: 'baseline' }}>
          <h3 style={{ fontSize: 18, margin: 0 }}>{item ? t('menuForm.editTitle') : t('common.newMenuItem')}</h3>
          <button className="btn btn-ghost btn-icon" onClick={onClose} style={{ marginLeft: 'auto' }}>
            <X />
          </button>
        </div>

        <div className="field">
          <label>{t('field.itemName')}</label>
          <input className="input" value={name} onChange={(e) => setName(e.target.value)} placeholder="Honey Oat Latte" />
        </div>
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
          <div className="field">
            <label>{t('field.category')}</label>
            <select className="input" value={category} onChange={(e) => setCategory(e.target.value as MenuItem['category'])}>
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
              value={sizeDefault ? sizeDefault.price : price}
              onChange={(e) => setPrice(e.target.value)}
              placeholder="25000"
              disabled={!!sizeDefault}
              title={sizeDefault ? t('sizes.priceFromSize', { size: sizeDefault.id.toUpperCase() }) : undefined}
            />
          </div>
        </div>
        <SizeEditor rows={sizes} onChange={setSizes} />
        <div className="field">
          <label>{t('field.description')}</label>
          <textarea className="input" value={description} onChange={(e) => setDescription(e.target.value)} placeholder={t('menuForm.descPlaceholder')} />
        </div>
        <label className="radio">
          <input type="checkbox" checked={available} onChange={(e) => setAvailable(e.target.checked)} />
          {t('menuForm.availableCounter')}
        </label>

        {error && <div style={{ fontSize: 13, color: '#c0392b' }}>{error}</div>}

        <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end' }}>
          <button className="btn btn-ghost" onClick={onClose}>
            {t('common.cancel')}
          </button>
          <button className="btn btn-primary" onClick={submit} disabled={saving}>
            {saving ? t('common.saving') : item ? t('common.save') : t('common.addItem')}
          </button>
        </div>
      </div>
    </div>
  );
}
