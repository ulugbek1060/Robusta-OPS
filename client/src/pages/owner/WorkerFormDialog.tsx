import { useState } from 'react';
import { useOwner } from './OwnerContext';
import { useUi } from '../../state/UiContext';
import { WORKER_ROLES, type Worker, type WorkerRole } from '../../types/worker';

/**
 * Add a worker, or edit one — including moving them to a different filial,
 * which is what "assigning staff to a branch" comes down to.
 */
export default function WorkerFormDialog({ worker, onClose }: { worker: Worker | null; onClose: () => void }) {
  const { branches, createWorker, updateWorker } = useOwner();
  const { flash } = useUi();
  const [form, setForm] = useState({
    name: worker?.name ?? '',
    phone: worker ? `+${worker.phone}` : '',
    password: '',
    role: (worker?.role ?? 'barista') as WorkerRole,
    branchId: worker?.branchId ?? branches[0]?.id ?? '',
    active: worker?.active ?? true,
  });
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setError('');
    try {
      if (worker) {
        // An empty password box means "leave the current one alone".
        const patch = {
          name: form.name,
          phone: form.phone,
          role: form.role,
          branchId: form.branchId,
          active: form.active,
          ...(form.password ? { password: form.password } : {}),
        };
        await updateWorker(worker.id, patch);
        flash(`${form.name} updated`);
      } else {
        await createWorker({ name: form.name, phone: form.phone, password: form.password, role: form.role, branchId: form.branchId, active: form.active });
        flash(`${form.name} added`);
      }
      onClose();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not save the worker.');
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <form className="dialog" onClick={(e) => e.stopPropagation()} onSubmit={submit}>
        <h3 style={{ fontSize: 19, margin: 0 }}>{worker ? `Edit ${worker.name}` : 'Add a worker'}</h3>

        <div className="field">
          <label>Full name</label>
          <input className="input" autoFocus value={form.name} onChange={(e) => setForm((f) => ({ ...f, name: e.target.value }))} placeholder="Dilnoza Karimova" />
        </div>

        <div className="field">
          <label>Phone number — this is their sign-in</label>
          <input className="input" type="tel" value={form.phone} onChange={(e) => setForm((f) => ({ ...f, phone: e.target.value }))} placeholder="+998 90 111 22 01" />
        </div>

        <div className="field">
          <label>{worker ? 'New password (leave blank to keep the current one)' : 'Password'}</label>
          <input
            className="input"
            type="password"
            value={form.password}
            onChange={(e) => setForm((f) => ({ ...f, password: e.target.value }))}
            placeholder={worker ? '••••••••' : 'At least 6 characters'}
            autoComplete="new-password"
          />
        </div>

        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
          <div className="field">
            <label>Branch</label>
            <select className="input" value={form.branchId} onChange={(e) => setForm((f) => ({ ...f, branchId: e.target.value }))}>
              {branches.map((b) => (
                <option key={b.id} value={b.id}>
                  {b.name}
                </option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>Role</label>
            <select className="input" value={form.role} onChange={(e) => setForm((f) => ({ ...f, role: e.target.value as WorkerRole }))}>
              {WORKER_ROLES.map((r) => (
                <option key={r} value={r} style={{ textTransform: 'capitalize' }}>
                  {r}
                </option>
              ))}
            </select>
          </div>
        </div>

        <label className="radio">
          <input type="checkbox" checked={form.active} onChange={(e) => setForm((f) => ({ ...f, active: e.target.checked }))} />
          Can sign in
        </label>

        {error && <div style={{ fontSize: 13, color: 'var(--color-accent-300)' }}>{error}</div>}

        <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 4 }}>
          <button className="btn btn-secondary" type="button" onClick={onClose}>
            Cancel
          </button>
          <button className="btn btn-primary" type="submit" disabled={saving}>
            {saving ? 'Saving…' : worker ? 'Save changes' : 'Add worker'}
          </button>
        </div>
      </form>
    </div>
  );
}
