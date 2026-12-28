import { useCallback, useEffect, useState, type ChangeEvent } from 'react';
import { PencilSimple, X } from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { STATUS_TAG_CLASS } from '../../lib/adminCalc';
import { sum } from '../../lib/format';
import type { Customer, CustomerStats } from '../../types/customer';
import type { Order } from '../../types/order';
import { errorMessage } from '../../lib/http';
import { useT } from '../../i18n/I18nContext';
import { PhoneInput } from '../../components/PhoneInput';
import { formatPhone, isPhoneComplete } from '../../lib/phone';
import { api } from '../../lib/api';
import type { PointsMove } from '../../types/loyalty';

type Draft = { name: string; phone: string; email: string };

function draftOf(c: Customer): Draft {
  return { name: c.name, phone: c.phone, email: c.email };
}

export default function CustomerDetailPanel({
  customer,
  onClose,
  onChanged,
}: {
  customer: Customer;
  onClose: () => void;
  /** After an edit or a points correction, so the list behind can refresh its row. */
  onChanged?: () => void;
}) {
  const { updateCustomer, adjustPoints } = useAdmin();
  const { flash } = useUi();
  const { t } = useT();
  const [editing, setEditing] = useState(false);
  const [draft, setDraft] = useState<Draft>(() => draftOf(customer));
  const [pointsInput, setPointsInput] = useState('');
  const [pointsNote, setPointsNote] = useState('');
  const [moves, setMoves] = useState<PointsMove[] | null>(null);
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    setDraft(draftOf(customer));
    setEditing(false);
    setError('');
    setPointsInput('');
    setPointsNote('');
  }, [customer.id]);

  const loadMoves = useCallback(() => {
    api
      .pointsMoves({ customerId: customer.id, limit: 8 })
      .then((p) => setMoves(p.docs))
      .catch(() => setMoves([]));
  }, [customer.id]);
  useEffect(loadMoves, [loadMoves]);

  const setField = (key: keyof Draft) => (e: ChangeEvent<HTMLInputElement>) => setDraft((d) => ({ ...d, [key]: e.target.value }));

  const save = async () => {
    if (!draft.name.trim() || !draft.phone.trim()) {
      setError(t('customer.nameRequired'));
      return;
    }
    if (draft.phone !== customer.phone && !isPhoneComplete(draft.phone)) {
      setError(t('common.phoneIncomplete'));
      return;
    }
    setSaving(true);
    setError('');
    try {
      await updateCustomer(customer.id, draft);
      onChanged?.();
      setEditing(false);
    } catch (err) {
      setError(errorMessage(err, t('customer.saveFailed')));
    } finally {
      setSaving(false);
    }
  };

  const applyPoints = async (delta: number) => {
    if (!pointsNote.trim()) {
      setError(t('customer.pointsNoteRequired'));
      return;
    }
    setError('');
    try {
      await adjustPoints(customer.id, delta, pointsNote.trim());
      onChanged?.();
      flash(t('customer.pointsFlash', { delta: `${delta > 0 ? '+' : ''}${delta}` }));
      setPointsInput('');
      setPointsNote('');
      loadMoves();
    } catch (err) {
      setError(errorMessage(err, t('customer.pointsFailed')));
    }
  };

  // This customer's own tickets and totals, from the server — not by sifting
  // the branch's whole order history on the client.
  const [detail, setDetail] = useState<{ orders: Order[]; stats: CustomerStats } | null>(null);
  useEffect(() => {
    let live = true;
    setDetail(null);
    api
      .getCustomer(customer.id)
      .then((d) => live && setDetail({ orders: d.orders, stats: d.stats }))
      .catch(() => live && setDetail({ orders: [], stats: { orderCount: 0, spent: 0, lastOrderAt: null } }));
    return () => {
      live = false;
    };
  }, [customer.id, customer.loyaltyPoints]);
  const history = detail?.orders ?? [];
  const spent = detail?.stats.spent ?? 0;
  const orderCount = detail?.stats.orderCount ?? 0;

  return (
    <>
    <div className="side-scrim" onClick={onClose} aria-hidden />
    <aside className="side-panel">
      <div style={{ display: 'flex', alignItems: 'flex-start', gap: 10, marginBottom: 4 }}>
        <div>
          <div className="text-muted" style={{ fontSize: 11, letterSpacing: '0.09em', textTransform: 'uppercase' }}>
            {t('col.customer')}
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 19 }}>{customer.name}</div>
        </div>
        <button className="btn btn-ghost btn-icon" onClick={onClose} style={{ marginLeft: 'auto' }} title={t('common.close')}>
          <X />
        </button>
      </div>

      <div style={{ display: 'flex', gap: 26, margin: '18px 0 20px' }}>
        <div>
          <div className="text-muted fs-12">
            {t('col.orders')}
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 18 }}>{detail ? orderCount : '…'}</div>
        </div>
        <div>
          <div className="text-muted fs-12">
            {t('col.spent')}
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 18 }}>{detail ? sum(spent) : '…'}</div>
        </div>
        <div>
          <div className="text-muted fs-12">
            {t('col.points')}
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 18 }}>{customer.loyaltyPoints}</div>
        </div>
      </div>

      <div style={{ display: 'grid', gap: 8, marginBottom: 20 }}>
        <div style={{ display: 'flex', gap: 8 }}>
          <input
            className="input"
            type="number"
            placeholder={t('customer.pointsPlaceholder')}
            value={pointsInput}
            onChange={(e) => setPointsInput(e.target.value)}
            style={{ width: 90 }}
          />
          <input
            className="input min-w-0"
            placeholder={t('customer.pointsNote')}
            value={pointsNote}
            maxLength={500}
            onChange={(e) => setPointsNote(e.target.value)}
            style={{ flex: 1 }}
          />
        </div>
        <button
          className="btn btn-secondary"
          onClick={() => applyPoints(Math.round(Number(pointsInput) || 0))}
          disabled={!pointsInput || !pointsNote.trim()}
        >
          {t('customer.apply')}
        </button>
        {!editing && error && <span className="fs-12" style={{ color: '#c0392b' }}>{error}</span>}
      </div>

      <div style={{ display: 'flex', alignItems: 'baseline', marginBottom: 11 }}>
        <span style={{ fontFamily: 'var(--font-heading)', fontSize: 15 }}>{t('customer.contact')}</span>
        {!editing && (
          <button className="btn btn-ghost" style={{ marginLeft: 'auto', fontSize: 12, gap: 5 }} onClick={() => setEditing(true)}>
            <PencilSimple />
            {t('common.edit')}
          </button>
        )}
      </div>

      {editing ? (
        <div style={{ display: 'grid', gap: 10, marginBottom: 20 }}>
          <div className="field">
            <label>{t('field.name')}</label>
            <input className="input" value={draft.name} onChange={setField('name')} />
          </div>
          <div className="field">
            <label>{t('field.phone')}</label>
            <PhoneInput value={draft.phone} onChange={(phone) => setDraft((d) => ({ ...d, phone }))} />
          </div>
          <div className="field">
            <label>{t('field.email')}</label>
            <input className="input" value={draft.email} onChange={setField('email')} />
          </div>
          {error && <span className="fs-12" style={{ color: '#c0392b' }}>{error}</span>}
          <div style={{ display: 'flex', gap: 8 }}>
            <button className="btn btn-ghost" onClick={() => { setDraft(draftOf(customer)); setEditing(false); setError(''); }}>
              {t('common.cancel')}
            </button>
            <button className="btn btn-primary" onClick={save} disabled={saving}>
              {saving ? t('common.saving') : t('common.save')}
            </button>
          </div>
        </div>
      ) : (
        <div className="fs-13" style={{ marginBottom: 20 }}>
          <div style={{ marginBottom: 3 }}>{formatPhone(customer.phone)}</div>
          <div className="text-muted">{customer.email || t('customer.noEmail')}</div>
        </div>
      )}

      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15, marginBottom: 10 }}>{t('customer.pointsHistory')}</div>
      <div style={{ display: 'grid', gap: 8, marginBottom: 20 }}>
        {moves?.map((m) => (
          <div key={m.id} className="fs-13" style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <div className="min-w-0">
              <div>{t(`points.reason.${m.reason}`)}</div>
              <div className="text-muted" style={{ fontSize: 11 }}>
                {[m.at.slice(0, 10), m.orderId ? `#${m.orderId}` : m.note, m.reason === 'manual' ? m.byName : ''].filter(Boolean).join(' · ')}
              </div>
            </div>
            <span className="ml-auto nowrap" style={{ fontFamily: 'var(--font-heading)', color: m.delta > 0 ? 'var(--color-green-ink)' : undefined }}>
              {m.delta > 0 ? `+${m.delta}` : m.delta}
            </span>
          </div>
        ))}
        {moves && moves.length === 0 && <div className="text-muted fs-13">{t('points.empty')}</div>}
      </div>

      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15, marginBottom: 10 }}>{t('nav.history')}</div>
      <div style={{ display: 'grid', gap: 10 }}>
        {history.slice(0, 12).map((o) => (
          <div key={o.id} className="fs-13" style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <div>
              <div className="fs-13" style={{ fontFamily: 'var(--font-heading)' }}>#{o.id}</div>
              <div className="text-muted" style={{ fontSize: 11 }}>
                {o.placedAt.slice(0, 10)}
              </div>
            </div>
            <span className={`tag ${STATUS_TAG_CLASS[o.status]}`} style={{ marginLeft: 'auto' }}>
              {t(`status.${o.status}`)}
            </span>
            <span className="nowrap">{sum(o.total)}</span>
          </div>
        ))}
        {detail && history.length === 0 && <div className="text-muted fs-13">{t('customer.noOrders')}</div>}
      </div>
    </aside>
    </>
  );
}
