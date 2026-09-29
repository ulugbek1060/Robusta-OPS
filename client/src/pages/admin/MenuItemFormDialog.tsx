import { useState } from 'react';
import { X } from '@phosphor-icons/react';
import { MENU_CATEGORIES, type MenuItem } from '../../types/menuItem';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { api } from '../../lib/api';
import { errorMessage } from '../../lib/http';

export default function MenuItemFormDialog({ item, onClose }: { item: MenuItem | null; onClose: () => void }) {
  const { refreshMenu } = useAdmin();
  const { flash } = useUi();
  const [name, setName] = useState(item?.name || '');
  const [category, setCategory] = useState(item?.category || 'Coffee');
  const [price, setPrice] = useState(item ? String(item.price) : '');
  const [description, setDescription] = useState(item?.description || '');
  const [available, setAvailable] = useState(item?.available ?? true);
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  const submit = async () => {
    const priceNum = Number(price);
    if (!name.trim() || !Number.isFinite(priceNum) || priceNum <= 0) {
      setError('Name and a price greater than zero are required.');
      return;
    }
    setSaving(true);
    setError('');
    try {
      const patch = { name: name.trim(), category, price: priceNum, description: description.trim(), available };
      if (item) await api.updateMenuItem(item.id, patch);
      else await api.createMenuItem(patch);
      await refreshMenu();
      flash(item ? 'Menu item updated' : 'Menu item added');
      onClose();
    } catch (err) {
      setError(errorMessage(err, 'Could not save the item.'));
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <div className="dialog" onClick={(e) => e.stopPropagation()}>
        <div style={{ display: 'flex', alignItems: 'baseline' }}>
          <h3 style={{ fontSize: 18, margin: 0 }}>{item ? 'Edit menu item' : 'New menu item'}</h3>
          <button className="btn btn-ghost btn-icon" onClick={onClose} style={{ marginLeft: 'auto' }}>
            <X />
          </button>
        </div>

        <div className="field">
          <label>Name</label>
          <input className="input" value={name} onChange={(e) => setName(e.target.value)} placeholder="Honey Oat Latte" />
        </div>
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
          <div className="field">
            <label>Category</label>
            <select className="input" value={category} onChange={(e) => setCategory(e.target.value as MenuItem['category'])}>
              {MENU_CATEGORIES.map((c) => (
                <option key={c} value={c}>
                  {c}
                </option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>Price, USD</label>
            <input className="input" value={price} onChange={(e) => setPrice(e.target.value)} placeholder="5.50" />
          </div>
        </div>
        <div className="field">
          <label>Description</label>
          <textarea className="input" value={description} onChange={(e) => setDescription(e.target.value)} placeholder="What's in it" />
        </div>
        <label className="radio">
          <input type="checkbox" checked={available} onChange={(e) => setAvailable(e.target.checked)} />
          Available on the counter-order picker
        </label>

        {error && <div style={{ fontSize: 13, color: '#c0392b' }}>{error}</div>}

        <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end' }}>
          <button className="btn btn-ghost" onClick={onClose}>
            Cancel
          </button>
          <button className="btn btn-primary" onClick={submit} disabled={saving}>
            {saving ? 'Saving…' : item ? 'Save changes' : 'Add item'}
          </button>
        </div>
      </div>
    </div>
  );
}
