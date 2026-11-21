import { useEffect, useState } from 'react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { api } from '../../lib/api';
import { useT } from '../../i18n/I18nContext';

export default function AdminSettings() {
  const { store, refreshStore } = useAdmin();
  const { flash } = useUi();
  const { t } = useT();
  const [form, setForm] = useState({ name: '', address: '', opensAt: '', closesAt: '', isOpen: true });
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (store) setForm({ name: store.name, address: store.address, opensAt: store.opensAt, closesAt: store.closesAt, isOpen: store.isOpen });
  }, [store]);

  const setField = (key: 'name' | 'address' | 'opensAt' | 'closesAt') => (e: React.ChangeEvent<HTMLInputElement>) =>
    setForm((f) => ({ ...f, [key]: e.target.value }));

  const save = async () => {
    setSaving(true);
    try {
      await api.updateStore(form);
      await refreshStore();
      flash(t('settings.saved'));
    } finally {
      setSaving(false);
    }
  };

  // Counted on the server: the context only holds today's live orders.
  const [counts, setCounts] = useState<{ completed: number; total: number } | null>(null);
  useEffect(() => {
    let live = true;
    Promise.all([api.countOrders({ status: 'completed' }), api.countOrders()])
      .then(([completed, total]) => live && setCounts({ completed, total }))
      .catch(() => undefined);
    return () => {
      live = false;
    };
  }, []);

  return (
    <div className="ad-two">
      <div className="surface" style={{ padding: 22, display: 'flex', flexDirection: 'column', gap: 16 }}>
        <h3 style={{ fontSize: 18, margin: 0 }}>{t('settings.title')}</h3>
        <div className="field">
          <label>{t('settings.storeName')}</label>
          <input className="input" value={form.name} onChange={setField('name')} />
        </div>
        <div className="field">
          <label>{t('field.address')}</label>
          <input className="input" value={form.address} onChange={setField('address')} />
        </div>
        <div className="ow-form-row">
          <div className="field">
            <label>{t('field.opens')}</label>
            <input className="input" value={form.opensAt} onChange={setField('opensAt')} />
          </div>
          <div className="field">
            <label>{t('field.closes')}</label>
            <input className="input" value={form.closesAt} onChange={setField('closesAt')} />
          </div>
        </div>
        <label className="radio">
          <input type="checkbox" checked={form.isOpen} onChange={(e) => setForm((f) => ({ ...f, isOpen: e.target.checked }))} />
          {t('settings.isOpen')}
        </label>
        <button className="btn btn-primary" onClick={save} disabled={saving} style={{ alignSelf: 'flex-start' }}>
          {saving ? t('common.saving') : t('settings.save')}
        </button>
      </div>
      <div className="surface" style={{ padding: 22 }}>
        <h3 style={{ fontSize: 18, margin: '0 0 12px' }}>{t('settings.glance')}</h3>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 10, fontSize: 14 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between' }}>
            <span className="text-muted">{t('settings.completed')}</span>
            <span className="num">{counts ? counts.completed.toLocaleString() : '…'}</span>
          </div>
          <div style={{ display: 'flex', justifyContent: 'space-between' }}>
            <span className="text-muted">{t('settings.total')}</span>
            <span className="num">{counts ? counts.total.toLocaleString() : '…'}</span>
          </div>
        </div>
      </div>
    </div>
  );
}
