import { useState } from 'react';
import { useOwner } from './OwnerContext';
import { useUi } from '../../state/UiContext';
import { WORKER_ROLES, type Worker, type WorkerRole } from '../../types/worker';
import { errorMessage } from '../../lib/http';
import { useT } from '../../i18n/I18nContext';

/**
 * Add a worker, or edit one — including moving them to a different filial,
 * which is what "assigning staff to a branch" comes down to.
 */
export default function WorkerFormDialog({ worker, onClose }: { worker: Worker | null; onClose: () => void }) {
  const { branches, createWorker, updateWorker } = useOwner();
  const { flash } = useUi();
  const { t } = useT();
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

  const set = <K extends keyof typeof form>(key: K, value: (typeof form)[K]) => setForm((f) => ({ ...f, [key]: value }));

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
        flash(t('common.updated', { name: form.name }));
      } else {
        await createWorker(form);
        flash(t('common.added', { name: form.name }));
      }
      onClose();
    } catch (err) {
      setError(errorMessage(err, t('workerForm.failed')));
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <form className="dialog" onClick={(e) => e.stopPropagation()} onSubmit={submit}>
        <h3 style={{ fontSize: 19, margin: 0 }}>{worker ? t('common.editNamed', { name: worker.name }) : t('workerForm.addTitle')}</h3>

        <div className="field">
          <label>{t('workerForm.fullName')}</label>
          <input className="input" autoFocus value={form.name} onChange={(e) => set('name', e.target.value)} placeholder="Dilnoza Karimova" />
        </div>

        <div className="field">
          <label>{t('workerForm.phone')}</label>
          <input className="input" type="tel" value={form.phone} onChange={(e) => set('phone', e.target.value)} placeholder="+998 90 111 22 01" />
        </div>

        <div className="field">
          <label>{worker ? t('workerForm.newPassword') : t('auth.password')}</label>
          <input
            className="input"
            type="password"
            value={form.password}
            onChange={(e) => set('password', e.target.value)}
            placeholder={worker ? '••••••••' : t('workerForm.minPassword')}
            autoComplete="new-password"
          />
        </div>

        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
          <div className="field">
            <label>{t('col.branch')}</label>
            <select className="input" value={form.branchId} onChange={(e) => set('branchId', e.target.value)}>
              {branches.map((b) => (
                <option key={b.id} value={b.id}>
                  {b.name}
                </option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>{t('workers.colRole')}</label>
            <select className="input" value={form.role} onChange={(e) => set('role', e.target.value as WorkerRole)}>
              {WORKER_ROLES.map((r) => (
                <option key={r} value={r}>
                  {t(`role.${r}`)}
                </option>
              ))}
            </select>
          </div>
        </div>

        <label className="radio">
          <input type="checkbox" checked={form.active} onChange={(e) => set('active', e.target.checked)} />
          {t('workerForm.canSignIn')}
        </label>

        {error && <div className="fs-13" style={{ color: 'var(--color-accent-300)' }}>{error}</div>}

        <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 4 }}>
          <button className="btn btn-secondary" type="button" onClick={onClose}>
            {t('common.cancel')}
          </button>
          <button className="btn btn-primary" type="submit" disabled={saving}>
            {saving ? t('common.saving') : worker ? t('common.save') : t('workers.add')}
          </button>
        </div>
      </form>
    </div>
  );
}
