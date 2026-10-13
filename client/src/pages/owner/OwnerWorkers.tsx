import { useMemo, useState } from 'react';
import { Plus, PencilSimple, Trash } from '@phosphor-icons/react';
import { useOwner } from './OwnerContext';
import { useUi } from '../../state/UiContext';
import WorkerFormDialog from './WorkerFormDialog';
import type { Worker } from '../../types/worker';
import { useT } from '../../i18n/I18nContext';

/** Displays the stored digits-only number in a readable form. */
function prettyPhone(phone: string): string {
  return phone.length > 9 ? `+${phone}` : phone;
}

export default function OwnerWorkers() {
  const { workers, branches, loading, branchName, deleteWorker } = useOwner();
  const { flash } = useUi();
  const { t } = useT();
  const [editing, setEditing] = useState<Worker | null>(null);
  const [creating, setCreating] = useState(false);
  const [confirming, setConfirming] = useState<Worker | null>(null);
  const [branchFilter, setBranchFilter] = useState('');

  const rows = useMemo(
    () => (branchFilter ? workers.filter((w) => w.branchId === branchFilter) : workers),
    [workers, branchFilter]
  );

  const remove = async (worker: Worker) => {
    await deleteWorker(worker.id);
    setConfirming(null);
    flash(t('common.removed', { name: worker.name }));
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div style={{ display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap' }}>
        <select className="input" value={branchFilter} onChange={(e) => setBranchFilter(e.target.value)} style={{ width: 'auto', minWidth: 180 }}>
          <option value="">{t('admin.allBranches')}</option>
          {branches.map((b) => (
            <option key={b.id} value={b.id}>
              {b.name}
            </option>
          ))}
        </select>
        <button className="btn btn-primary" onClick={() => setCreating(true)} style={{ gap: 6, marginLeft: 'auto' }} disabled={branches.length === 0}>
          <Plus /> {t('workers.add')}
        </button>
      </div>

      {branches.length === 0 && !loading && (
        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 32, boxShadow: 'var(--shadow-sm)', textAlign: 'center' }}>
          <h3 style={{ fontSize: 18, margin: '0 0 6px' }}>{t('workers.needBranch')}</h3>
          <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
            {t('workers.needBranchHint')}
          </p>
        </div>
      )}

      {branches.length > 0 && (
        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)', padding: 4 }}>
          <div className="ad-scroll">
            <table className="table">
              <thead>
                <tr>
                  <th>{t('col.name')}</th>
                  <th>{t('workers.colPhone')}</th>
                  <th>{t('col.branch')}</th>
                  <th>{t('workers.colRole')}</th>
                  <th>{t('col.status')}</th>
                  <th />
                </tr>
              </thead>
              <tbody>
                {rows.map((w) => (
                  <tr key={w.id}>
                    <td style={{ fontFamily: 'var(--font-heading)' }}>{w.name}</td>
                    <td style={{ fontVariantNumeric: 'tabular-nums' }}>{prettyPhone(w.phone)}</td>
                    <td>{branchName(w.branchId)}</td>
                    <td>{t(`role.${w.role}`)}</td>
                    <td>
                      <span className={`tag ${w.active ? 'tag-teal' : 'tag-neutral'}`}>{w.active ? t('workers.active') : t('workers.disabled')}</span>
                    </td>
                    <td style={{ textAlign: 'right', whiteSpace: 'nowrap' }}>
                      <button className="btn btn-ghost btn-icon" onClick={() => setEditing(w)} title={t('common.edit')}>
                        <PencilSimple />
                      </button>
                      <button className="btn btn-ghost btn-icon" onClick={() => setConfirming(w)} title={t('common.remove')}>
                        <Trash />
                      </button>
                    </td>
                  </tr>
                ))}
                {rows.length === 0 && (
                  <tr>
                    <td colSpan={6} className="text-muted" style={{ textAlign: 'center', padding: 28 }}>
                      {loading ? t('common.loading') : t('workers.empty')}
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {(creating || editing) && <WorkerFormDialog worker={editing} onClose={() => { setCreating(false); setEditing(null); }} />}

      {confirming && (
        <div className="dialog-backdrop" onClick={() => setConfirming(null)}>
          <div className="dialog" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ fontSize: 19, margin: 0 }}>{t('common.removeNamed', { name: confirming.name })}</h3>
            <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
              {t('workers.confirmBody')}
            </p>
            <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 4 }}>
              <button className="btn btn-secondary" onClick={() => setConfirming(null)}>
                {t('common.cancel')}
              </button>
              <button className="btn btn-primary" onClick={() => remove(confirming)}>
                {t('common.remove')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
