import { useEffect, useState, type ChangeEvent } from 'react';
import { PencilSimple, X } from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { STATUS_TAG_CLASS } from '../../lib/adminCalc';
import { usd } from '../../lib/format';
import type { Customer } from '../../types/customer';
import { errorMessage } from '../../lib/http';

type Draft = { name: string; phone: string; email: string };

function draftOf(c: Customer): Draft {
  return { name: c.name, phone: c.phone, email: c.email };
}

export default function CustomerDetailPanel({ customer, onClose }: { customer: Customer; onClose: () => void }) {
  const { orders, updateCustomer, adjustPoints } = useAdmin();
  const { flash } = useUi();
  const [editing, setEditing] = useState(false);
  const [draft, setDraft] = useState<Draft>(() => draftOf(customer));
  const [pointsInput, setPointsInput] = useState('');
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    setDraft(draftOf(customer));
    setEditing(false);
    setError('');
    setPointsInput('');
  }, [customer.id]);

  const setField = (key: keyof Draft) => (e: ChangeEvent<HTMLInputElement>) => setDraft((d) => ({ ...d, [key]: e.target.value }));

  const save = async () => {
    if (!draft.name.trim() || !draft.phone.trim()) {
      setError('Name and phone are required.');
      return;
    }
    setSaving(true);
    setError('');
    try {
      await updateCustomer(customer.id, draft);
      setEditing(false);
    } catch (err) {
      setError(errorMessage(err, 'Could not save changes.'));
    } finally {
      setSaving(false);
    }
  };

  const applyPoints = async (delta: number) => {
    try {
      await adjustPoints(customer.id, delta);
      flash(`${delta > 0 ? '+' : ''}${delta} points`);
      setPointsInput('');
    } catch (err) {
      setError(errorMessage(err, 'Could not adjust points.'));
    }
  };

  const history = orders.filter((o) => o.customerId === customer.id).sort((a, b) => (a.placedAt < b.placedAt ? 1 : -1));
  const spent = history.filter((o) => o.status === 'completed').reduce((a, o) => a + o.total, 0);

  return (
    <div
      style={{
        width: 360,
        flex: 'none',
        position: 'sticky',
        top: 24,
        alignSelf: 'flex-start',
        background: 'var(--color-surface)',
        borderRadius: 'var(--radius-md)',
        boxShadow: 'var(--shadow-sm)',
        padding: 20,
        animation: 'adFade .2s ease both',
      }}
    >
      <div style={{ display: 'flex', alignItems: 'flex-start', gap: 10, marginBottom: 4 }}>
        <div>
          <div className="text-muted" style={{ fontSize: 11, letterSpacing: '0.09em', textTransform: 'uppercase' }}>
            Customer
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 19 }}>{customer.name}</div>
        </div>
        <button className="btn btn-ghost btn-icon" onClick={onClose} style={{ marginLeft: 'auto' }} title="Close">
          <X />
        </button>
      </div>

      <div style={{ display: 'flex', gap: 26, margin: '18px 0 20px' }}>
        <div>
          <div className="text-muted" style={{ fontSize: 12 }}>
            Orders
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 18 }}>{history.length}</div>
        </div>
        <div>
          <div className="text-muted" style={{ fontSize: 12 }}>
            Spent
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 18 }}>{usd(spent)}</div>
        </div>
        <div>
          <div className="text-muted" style={{ fontSize: 12 }}>
            Points
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 18 }}>{customer.loyaltyPoints}</div>
        </div>
      </div>

      <div style={{ display: 'flex', gap: 8, marginBottom: 20 }}>
        <input
          className="input"
          type="number"
          placeholder="Points ±"
          value={pointsInput}
          onChange={(e) => setPointsInput(e.target.value)}
          style={{ width: 90 }}
        />
        <button className="btn btn-secondary" onClick={() => applyPoints(Math.round(Number(pointsInput) || 0))} disabled={!pointsInput}>
          Apply
        </button>
      </div>

      <div style={{ display: 'flex', alignItems: 'baseline', marginBottom: 11 }}>
        <span style={{ fontFamily: 'var(--font-heading)', fontSize: 15 }}>Contact</span>
        {!editing && (
          <button className="btn btn-ghost" style={{ marginLeft: 'auto', fontSize: 12, gap: 5 }} onClick={() => setEditing(true)}>
            <PencilSimple />
            Edit
          </button>
        )}
      </div>

      {editing ? (
        <div style={{ display: 'grid', gap: 10, marginBottom: 20 }}>
          <div className="field">
            <label>Name</label>
            <input className="input" value={draft.name} onChange={setField('name')} />
          </div>
          <div className="field">
            <label>Phone</label>
            <input className="input" value={draft.phone} onChange={setField('phone')} />
          </div>
          <div className="field">
            <label>Email</label>
            <input className="input" value={draft.email} onChange={setField('email')} />
          </div>
          {error && <span style={{ fontSize: 12, color: '#c0392b' }}>{error}</span>}
          <div style={{ display: 'flex', gap: 8 }}>
            <button className="btn btn-ghost" onClick={() => { setDraft(draftOf(customer)); setEditing(false); setError(''); }}>
              Cancel
            </button>
            <button className="btn btn-primary" onClick={save} disabled={saving}>
              {saving ? 'Saving…' : 'Save changes'}
            </button>
          </div>
        </div>
      ) : (
        <div style={{ fontSize: 13, marginBottom: 20 }}>
          <div style={{ marginBottom: 3 }}>{customer.phone}</div>
          <div className="text-muted">{customer.email || 'No email on file'}</div>
        </div>
      )}

      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15, marginBottom: 10 }}>Order history</div>
      <div style={{ display: 'grid', gap: 10 }}>
        {history.slice(0, 12).map((o) => (
          <div key={o.id} style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13 }}>
            <div>
              <div style={{ fontFamily: 'var(--font-heading)', fontSize: 13 }}>#{o.id}</div>
              <div className="text-muted" style={{ fontSize: 11 }}>
                {o.placedAt.slice(0, 10)}
              </div>
            </div>
            <span className={`tag ${STATUS_TAG_CLASS[o.status]}`} style={{ marginLeft: 'auto', textTransform: 'capitalize' }}>
              {o.status}
            </span>
            <span style={{ whiteSpace: 'nowrap' }}>{usd(o.total)}</span>
          </div>
        ))}
        {history.length === 0 && <div className="text-muted" style={{ fontSize: 13 }}>No orders yet.</div>}
      </div>
    </div>
  );
}
