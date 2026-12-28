import { useEffect, useState, type FormEvent } from 'react';
import { PencilSimple, Snowflake, SunHorizon, X } from '@phosphor-icons/react';
import { ownerApi } from '../../lib/ownerApi';
import { errorMessage } from '../../lib/http';
import { sum } from '../../lib/format';
import { useUi } from '../../state/UiContext';
import { useT } from '../../i18n/I18nContext';
import { PhoneInput } from '../../components/PhoneInput';
import { formatPhone } from '../../lib/phone';
import { intlLocale } from '../../i18n/lang';
import type { AppUserDetail } from '../../types/appUser';
import type { OrderStatus } from '../../types/order';
import type { MsgKey } from '../../i18n/en';

type Mode = 'view' | 'edit' | 'freeze';

/**
 * One app user: their details and latest orders, with corrections to the
 * profile and freezing the account. `onChanged` gets the saved person so the
 * list behind can update its row.
 */
export default function AppUserDialog({ id, onClose, onChanged }: { id: string; onClose: () => void; onChanged: (u: AppUserDetail) => void }) {
  const { t, lang } = useT();
  const { flash } = useUi();
  const [user, setUser] = useState<AppUserDetail | null>(null);
  const [mode, setMode] = useState<Mode>('view');
  const [form, setForm] = useState({ fullName: '', birthDate: '', phone: '' });
  const [reason, setReason] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    let live = true;
    ownerApi
      .appUser(id)
      .then((u) => live && setUser(u))
      .catch((err) => live && setError(errorMessage(err, t('common.somethingWrong'))));
    return () => {
      live = false;
    };
  }, [id, t]);

  const date = (iso: string | null) => (iso ? new Date(iso).toLocaleDateString(intlLocale(lang)) : '—');
  const name = (u: AppUserDetail) => u.fullName || formatPhone(u.phone);

  const go = (next: Mode) => {
    setError('');
    setMode(next);
    if (next === 'edit' && user) setForm({ fullName: user.fullName, birthDate: user.birthDate ?? '', phone: user.phone });
    if (next === 'freeze') setReason('');
  };

  /** Runs a change, shows the saved person and tells the list. */
  const run = async (call: () => Promise<AppUserDetail>, done: (u: AppUserDetail) => string) => {
    setBusy(true);
    setError('');
    try {
      const saved = await call();
      setUser(saved);
      onChanged(saved);
      setMode('view');
      flash(done(saved));
    } catch (err) {
      setError(errorMessage(err, t('common.somethingWrong')));
    } finally {
      setBusy(false);
    }
  };

  const save = (e: FormEvent) => {
    e.preventDefault();
    void run(() => ownerApi.updateAppUser(id, form), (u) => t('common.updated', { name: name(u) }));
  };

  const freeze = (e: FormEvent) => {
    e.preventDefault();
    void run(() => ownerApi.freezeAppUser(id, reason), (u) => t('users.freeze.done', { name: name(u) }));
  };

  const unfreeze = () => void run(() => ownerApi.unfreezeAppUser(id), (u) => t('users.unfreeze.done', { name: name(u) }));

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <div className="dialog au-dialog" role="dialog" aria-modal="true" aria-labelledby="au-title" onClick={(e) => e.stopPropagation()}>
        <div className="au-head">
          <div style={{ minWidth: 0 }}>
            <h3 id="au-title">{user ? user.fullName || t('users.noProfile') : '…'}</h3>
            {user && <div className="text-muted fs-13 num">{formatPhone(user.phone)}</div>}
          </div>
          {user && <span className={`tag ${user.frozen ? 'tag-danger' : 'tag-teal'}`}>{t(user.frozen ? 'users.frozen' : 'users.active')}</span>}
          <button className="btn btn-ghost btn-icon" onClick={onClose} aria-label={t('common.close')}>
            <X />
          </button>
        </div>

        {user?.frozen && mode !== 'freeze' && (
          <div className="au-frozen">
            <strong>{t('users.detail.frozenBy', { date: date(user.frozenAt), by: user.frozenBy || '—' })}</strong>
            <span>{user.frozenReason}</span>
          </div>
        )}

        {user && mode === 'view' && (
          <>
            <dl className="au-facts">
              {[
                ['users.col.birth', user.birthDate ? date(`${user.birthDate}T00:00:00`) : '—'],
                ['users.col.joined', date(user.createdAt)],
                ['users.col.orders', String(user.orders)],
                ['users.col.lastOrder', date(user.lastOrderAt)],
              ].map(([label, value]) => (
                <div key={label}>
                  <dt>{t(label as MsgKey)}</dt>
                  <dd>{value}</dd>
                </div>
              ))}
            </dl>
            <div className="text-muted fs-13">{user.devices ? t('users.detail.devices', { n: user.devices }) : t('users.detail.noDevices')}</div>

            <h4 className="au-sub">{t('users.detail.recent')}</h4>
            {user.recentOrders.length === 0 ? (
              <div className="text-muted fs-13">{t('users.detail.noOrders')}</div>
            ) : (
              <ul className="au-orders">
                {user.recentOrders.map((o) => (
                  <li key={o.id}>
                    <span className="num">#{o.id}</span>
                    <span className="text-muted">
                      {o.branchName} · {date(o.placedAt)}
                    </span>
                    <span className="tag tag-neutral">{t(`status.${o.status as OrderStatus}`)}</span>
                    <span className="num au-total">{sum(o.total)}</span>
                  </li>
                ))}
              </ul>
            )}

            <div className="au-actions">
              <button className="btn btn-secondary" onClick={() => go('edit')}>
                <PencilSimple /> {t('common.edit')}
              </button>
              {user.frozen ? (
                <button className="btn btn-primary" onClick={unfreeze} disabled={busy}>
                  <SunHorizon /> {t('users.unfreeze')}
                </button>
              ) : (
                <button className="btn btn-danger" onClick={() => go('freeze')}>
                  <Snowflake /> {t('users.freeze')}
                </button>
              )}
            </div>
          </>
        )}

        {user && mode === 'edit' && (
          <form className="au-form" onSubmit={save}>
            <div className="field">
              <label htmlFor="au-name">{t('workerForm.fullName')}</label>
              <input id="au-name" className="input" autoFocus value={form.fullName} onChange={(e) => setForm({ ...form, fullName: e.target.value })} />
            </div>
            <div className="field">
              <label htmlFor="au-birth">{t('users.col.birth')}</label>
              <input id="au-birth" className="input" type="date" value={form.birthDate} onChange={(e) => setForm({ ...form, birthDate: e.target.value })} />
            </div>
            <div className="field">
              <label htmlFor="au-phone">{t('workers.colPhone')}</label>
              <PhoneInput id="au-phone" required value={form.phone} onChange={(phone) => setForm((f) => ({ ...f, phone }))} />
              <span className="text-muted fs-12">{t('users.detail.phoneHint')}</span>
            </div>
            <div className="au-actions">
              <button className="btn btn-secondary" type="button" onClick={() => go('view')}>
                {t('common.cancel')}
              </button>
              <button className="btn btn-primary" disabled={busy}>
                {busy ? t('common.saving') : t('common.save')}
              </button>
            </div>
          </form>
        )}

        {user && mode === 'freeze' && (
          <form className="au-form" onSubmit={freeze}>
            <p className="fs-13" style={{ margin: 0 }}>
              {t('users.freeze.hint')}
            </p>
            <div className="field">
              <label htmlFor="au-reason">{t('users.freeze.reason')}</label>
              <textarea id="au-reason" className="input" rows={3} maxLength={300} autoFocus value={reason} onChange={(e) => setReason(e.target.value)} />
            </div>
            <div className="au-actions">
              <button className="btn btn-secondary" type="button" onClick={() => go('view')}>
                {t('common.cancel')}
              </button>
              <button className="btn btn-danger" disabled={busy || !reason.trim()}>
                <Snowflake /> {t('users.freeze.confirm')}
              </button>
            </div>
          </form>
        )}

        {error && <div className="fs-13" style={{ color: 'var(--color-accent-300)' }}>{error}</div>}
      </div>
    </div>
  );
}
