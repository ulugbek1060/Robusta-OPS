import { useEffect, useState } from 'react';
import { MagnifyingGlass } from '@phosphor-icons/react';
import { ownerApi } from '../../lib/ownerApi';
import { errorMessage } from '../../lib/http';
import type { Page } from '../../lib/paged';
import type { AppUser } from '../../types/appUser';
import AppUserDialog from './AppUserDialog';
import { useT } from '../../i18n/I18nContext';
import { intlLocale } from '../../i18n/lang';
import Pagination from '../admin/Pagination';

const STATUSES = ['', 'active', 'frozen'] as const;
type Status = (typeof STATUSES)[number];

/** How long typing pauses before the search runs. */
const SEARCH_DELAY_MS = 300;

/**
 * Everyone signed up in the customer mobile app, newest first. A row opens the
 * person's details, where the owner corrects them or freezes the account.
 * People delete their own accounts, in the app or on /delete-account.
 */
export default function OwnerAppUsers() {
  const { t, lang } = useT();
  const [typed, setTyped] = useState('');
  const [q, setQ] = useState('');
  const [page, setPage] = useState(1);
  const [limit, setLimit] = useState(25);
  const [data, setData] = useState<Page<AppUser> | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const [status, setStatus] = useState<Status>('');
  const [open, setOpen] = useState<string | null>(null);

  useEffect(() => {
    const timer = setTimeout(() => {
      setQ(typed.trim());
      setPage(1);
    }, SEARCH_DELAY_MS);
    return () => clearTimeout(timer);
  }, [typed]);

  useEffect(() => {
    let live = true;
    setLoading(true);
    ownerApi
      .appUsers({ q, page, limit, status: status || undefined })
      .then((d) => {
        if (!live) return;
        setData(d);
        setError('');
      })
      .catch((err) => live && setError(errorMessage(err, t('common.somethingWrong'))))
      .finally(() => live && setLoading(false));
    return () => {
      live = false;
    };
  }, [q, page, limit, status, t]);

  const date = (iso: string | null) => (iso ? new Date(iso).toLocaleDateString(intlLocale(lang)) : '—');

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
      <div className="ow-shop-toolbar">
        <label className="ow-users-search">
          <MagnifyingGlass aria-hidden />
          <input className="input" type="search" value={typed} onChange={(e) => setTyped(e.target.value)} placeholder={t('users.search')} />
        </label>
        <div className="ow-users-status" role="radiogroup">
          {STATUSES.map((s) => (
            <button
              key={s}
              role="radio"
              aria-checked={status === s}
              className={`tag ${status === s ? 'tag-teal' : 'tag-neutral'}`}
              onClick={() => {
                setStatus(s);
                setPage(1);
              }}
            >
              {t(`users.filter.${s || 'all'}`)}
            </button>
          ))}
        </div>
        {data && <span className="text-muted fs-13 ml-auto">{t('users.total', { n: data.totalDocs })}</span>}
      </div>

      {error && <div className="fs-13" style={{ color: 'var(--color-accent-300)' }}>{error}</div>}

      <div className="ad-scroll surface" style={{ borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)' }}>
        <table className="table" style={{ minWidth: 760 }}>
          <thead>
            <tr>
              <th>{t('col.name')}</th>
              <th>{t('workers.colPhone')}</th>
              <th>{t('users.col.birth')}</th>
              <th>{t('users.col.joined')}</th>
              <th className="text-right">{t('users.col.orders')}</th>
              <th>{t('users.col.lastOrder')}</th>
              <th>{t('users.col.status')}</th>
            </tr>
          </thead>
          <tbody>
            {data?.docs.map((u) => (
              <tr key={u.id} className="ow-users-row" tabIndex={0} onClick={() => setOpen(u.id)} onKeyDown={(e) => e.key === 'Enter' && setOpen(u.id)}>
                <td style={{ fontFamily: 'var(--font-heading)' }}>
                  {u.fullName || <span className="text-muted fs-13">{t('users.noProfile')}</span>}
                </td>
                <td className="num nowrap">+{u.phone}</td>
                <td className="nowrap">{u.birthDate ? date(`${u.birthDate}T00:00:00`) : '—'}</td>
                <td className="nowrap">{date(u.createdAt)}</td>
                <td className="text-right">{u.orders}</td>
                <td className="nowrap">{date(u.lastOrderAt)}</td>
                <td>
                  <span className={`tag ${u.frozen ? 'tag-danger' : 'tag-teal'}`}>{t(u.frozen ? 'users.frozen' : 'users.active')}</span>
                </td>
              </tr>
            ))}
            {data && data.docs.length === 0 && (
              <tr>
                <td colSpan={7} className="text-muted" style={{ textAlign: 'center', padding: 28 }}>
                  {q || status ? t('users.noMatch') : t('users.empty')}
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
      {data && data.totalDocs > 10 && (
        <Pagination
          {...data}
          loading={loading}
          onPage={setPage}
          onLimit={(n) => {
            setLimit(n);
            setPage(1);
          }}
        />
      )}
      {open && (
        <AppUserDialog
          id={open}
          onClose={() => setOpen(null)}
          onChanged={(u) => setData((d) => d && { ...d, docs: d.docs.map((row) => (row.id === u.id ? { ...row, ...u } : row)) })}
        />
      )}
    </div>
  );
}
