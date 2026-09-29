import { useState } from 'react';
import { useOwner } from './OwnerContext';
import { useUi } from '../../state/UiContext';
import type { Branch } from '../../types/branch';
import { errorMessage } from '../../lib/http';

/** Blank unless the branch already has a coordinate. */
function coordText(v: number | null | undefined): string {
  return typeof v === 'number' ? String(v) : '';
}

/** Add a filial, or edit the one passed in. */
export default function BranchFormDialog({ branch, onClose }: { branch: Branch | null; onClose: () => void }) {
  const { createBranch, updateBranch } = useOwner();
  const { flash } = useUi();
  const [form, setForm] = useState({
    name: branch?.name ?? '',
    address: branch?.address ?? '',
    phone: branch?.phone ?? '',
    lat: coordText(branch?.lat),
    lng: coordText(branch?.lng),
    opensAt: branch?.opensAt ?? '07:00',
    closesAt: branch?.closesAt ?? '21:00',
    isOpen: branch?.isOpen ?? true,
  });
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  const field = (key: 'name' | 'address' | 'phone' | 'lat' | 'lng' | 'opensAt' | 'closesAt') => (e: React.ChangeEvent<HTMLInputElement>) =>
    setForm((f) => ({ ...f, [key]: e.target.value }));

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setError('');
    try {
      // Empty boxes clear the location; the server refuses one without the other.
      const payload = {
        name: form.name,
        address: form.address,
        phone: form.phone,
        opensAt: form.opensAt,
        closesAt: form.closesAt,
        isOpen: form.isOpen,
        lat: form.lat.trim() === '' ? null : Number(form.lat),
        lng: form.lng.trim() === '' ? null : Number(form.lng),
      };
      if (branch) {
        await updateBranch(branch.id, payload);
        flash(`${form.name} updated`);
      } else {
        await createBranch(payload);
        flash(`${form.name} added`);
      }
      onClose();
    } catch (err) {
      setError(errorMessage(err, 'Could not save the branch.'));
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <form className="dialog" onClick={(e) => e.stopPropagation()} onSubmit={submit}>
        <h3 style={{ fontSize: 19, margin: 0 }}>{branch ? `Edit ${branch.name}` : 'Add a branch'}</h3>

        <div className="field">
          <label>Branch name</label>
          <input className="input" autoFocus value={form.name} onChange={field('name')} placeholder="Mill Lane" />
        </div>

        <div className="field">
          <label>Address</label>
          <input className="input" value={form.address} onChange={field('address')} placeholder="14 Mill Lane, Riverside" />
        </div>

        <div className="field">
          <label>Phone</label>
          <input className="input" value={form.phone} onChange={field('phone')} placeholder="+998 71 200 10 14" />
        </div>

        <div>
          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
            <div className="field">
              <label>Latitude</label>
              <input className="input" type="number" step="any" min={-90} max={90} value={form.lat} onChange={field('lat')} placeholder="41.31128" />
            </div>
            <div className="field">
              <label>Longitude</label>
              <input className="input" type="number" step="any" min={-180} max={180} value={form.lng} onChange={field('lng')} placeholder="69.27968" />
            </div>
          </div>
          <div className="text-muted" style={{ fontSize: 12, marginTop: 2 }}>
            Right-click the spot in Google Maps and paste the pair. Leave both blank for no location.
          </div>
        </div>

        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
          <div className="field">
            <label>Opens</label>
            <input className="input" value={form.opensAt} onChange={field('opensAt')} placeholder="07:00" />
          </div>
          <div className="field">
            <label>Closes</label>
            <input className="input" value={form.closesAt} onChange={field('closesAt')} placeholder="21:00" />
          </div>
        </div>

        <label className="radio">
          <input type="checkbox" checked={form.isOpen} onChange={(e) => setForm((f) => ({ ...f, isOpen: e.target.checked }))} />
          Trading right now
        </label>

        {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}

        <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 4 }}>
          <button className="btn btn-secondary" type="button" onClick={onClose}>
            Cancel
          </button>
          <button className="btn btn-primary" type="submit" disabled={saving}>
            {saving ? 'Saving…' : branch ? 'Save changes' : 'Add branch'}
          </button>
        </div>
      </form>
    </div>
  );
}
