import { useState } from 'react';
import { Minus, Plus, X } from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { sum } from '../../lib/format';
import { errorMessage } from '../../lib/http';
import { useT } from '../../i18n/I18nContext';

export default function CounterOrderDialog({ onClose }: { onClose: () => void }) {
  const { menu, createOrder } = useAdmin();
  const { flash } = useUi();
  const { t } = useT();

  const [qtyById, setQtyById] = useState<Record<string, number>>({});
  const [customerName, setCustomerName] = useState('');
  const [customerPhone, setCustomerPhone] = useState('');
  const [channel, setChannel] = useState<'counter' | 'kiosk' | 'app'>('counter');
  const [note, setNote] = useState('');
  const [error, setError] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const available = menu.filter((m) => m.available && !m.archived);
  const lines = Object.entries(qtyById).filter(([, qty]) => qty > 0);
  const total = lines.reduce((a, [id, qty]) => {
    const item = available.find((m) => m.id === id);
    return a + (item ? item.price * qty : 0);
  }, 0);

  const bump = (id: string, delta: number) => setQtyById((prev) => ({ ...prev, [id]: Math.max(0, (prev[id] || 0) + delta) }));

  const submit = async () => {
    if (lines.length === 0) {
      setError(t('counter.addOne'));
      return;
    }
    setSubmitting(true);
    setError('');
    try {
      const order = await createOrder({
        channel,
        customerName: customerName.trim() || t('counter.walkIn'),
        customerPhone: customerPhone.trim(),
        note: note.trim(),
        lines: lines.map(([menuItemId, qty]) => ({ menuItemId, qty })),
      });
      flash(t('counter.placed', { id: order.id }));
      onClose();
    } catch (err) {
      setError(errorMessage(err, t('counter.failed')));
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <div className="dialog" onClick={(e) => e.stopPropagation()}>
        <div style={{ display: 'flex', alignItems: 'baseline' }}>
          <h3 style={{ fontSize: 18, margin: 0 }}>{t('admin.counterOrder')}</h3>
          <button className="btn btn-ghost btn-icon" onClick={onClose} style={{ marginLeft: 'auto' }}>
            <X />
          </button>
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 8, maxHeight: 280, overflowY: 'auto' }}>
          {available.map((item) => {
            const qty = qtyById[item.id] || 0;
            return (
              <div key={item.id} style={{ display: 'flex', alignItems: 'center', gap: 10, padding: '8px 4px', borderBottom: '1px solid var(--color-divider)' }}>
                <div style={{ flex: 1, minWidth: 0 }}>
                  <div style={{ fontSize: 14 }}>{item.name}</div>
                  <div className="text-muted" style={{ fontSize: 12 }}>
                    {sum(item.price)} · {t(`category.${item.category}`)}
                  </div>
                </div>
                <button className="btn btn-secondary btn-icon" onClick={() => bump(item.id, -1)} disabled={qty === 0}>
                  <Minus />
                </button>
                <span style={{ minWidth: 20, textAlign: 'center', fontFamily: 'var(--font-heading)' }}>{qty}</span>
                <button className="btn btn-secondary btn-icon" onClick={() => bump(item.id, 1)}>
                  <Plus />
                </button>
              </div>
            );
          })}
          {available.length === 0 && <div className="text-muted" style={{ fontSize: 13, padding: '20px 0' }}>{t('counter.noItems')}</div>}
        </div>

        <div className="field">
          <label>{t('counter.channel')}</label>
          <select className="input" value={channel} onChange={(e) => setChannel(e.target.value as typeof channel)}>
            <option value="counter">{t('channel.counter')}</option>
            <option value="kiosk">{t('channel.kiosk')}</option>
            <option value="app">{t('channel.app')}</option>
          </select>
        </div>
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
          <div className="field">
            <label>{t('counter.customerName')}</label>
            <input className="input" value={customerName} onChange={(e) => setCustomerName(e.target.value)} placeholder={t('counter.walkIn')} />
          </div>
          <div className="field">
            <label>{t('counter.phone')}</label>
            <input className="input" value={customerPhone} onChange={(e) => setCustomerPhone(e.target.value)} placeholder={t('counter.optional')} />
          </div>
        </div>
        <div className="field">
          <label>{t('counter.note')}</label>
          <input className="input" value={note} onChange={(e) => setNote(e.target.value)} placeholder={t('counter.notePlaceholder')} />
        </div>

        {error && <div style={{ fontSize: 13, color: '#c0392b' }}>{error}</div>}

        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 18 }}>{sum(total)}</div>
          <button className="btn btn-primary" style={{ marginLeft: 'auto' }} onClick={submit} disabled={submitting}>
            {submitting ? t('counter.placing') : t('counter.place')}
          </button>
        </div>
      </div>
    </div>
  );
}
