import { useCallback, useEffect, useMemo, useState } from 'react';
import { ArrowDown, ArrowUp, DotsSixVertical, Images, PencilSimple, Plus, Trash } from '@phosphor-icons/react';
import { ownerApi } from '../../lib/ownerApi';
import { ApiError, errorMessage } from '../../lib/http';
import { useOwner } from './OwnerContext';
import { useUi } from '../../state/UiContext';
import { useT } from '../../i18n/I18nContext';
import { intlLocale } from '../../i18n/lang';
import { BANNER_LANGS, type Banner, type BannerLang, type BannerList, type BannerState } from '../../types/banner';
import BannerDialog from './BannerDialog';
import { formatTashkent } from './bannerTime';

const STATE_TAG: Record<BannerState, string> = {
  active: 'tag-teal',
  off: 'tag-neutral',
  scheduled: 'tag-accent',
  expired: 'tag-neutral',
  nowhere: 'tag-danger',
};

/** The owner's banner list (docs/banners.md §4). */
export default function OwnerBanners() {
  const { branches } = useOwner();
  const { flash } = useUi();
  const { t, lang } = useT();
  const [list, setList] = useState<BannerList | null>(null);
  const [error, setError] = useState('');
  const [editing, setEditing] = useState<Banner | 'new' | null>(null);
  const [deleting, setDeleting] = useState<Banner | null>(null);
  const [busy, setBusy] = useState(false);
  const [dragId, setDragId] = useState<string | null>(null);

  const load = useCallback(async () => {
    try {
      setList(await ownerApi.banners());
      setError('');
    } catch (err) {
      setError(errorMessage(err, t('list.loadFailed')));
    }
  }, [t]);

  useEffect(() => {
    void load();
  }, [load]);

  const docs = list?.docs ?? [];
  const maxActive = list?.maxActive ?? 10;
  const onCount = docs.filter((b) => b.active).length;
  const liveCount = docs.filter((b) => b.state === 'active').length;
  const atLimit = onCount >= maxActive;

  const branchName = (id: string) => branches.find((b) => b.id === id)?.name ?? t('banners.form.unknownBranch');

  /** Saves a new order; on a stale list the server says 409 and the list reloads. */
  const saveOrder = async (ids: string[]) => {
    if (!list) return;
    const before = list;
    const byId = new Map(list.docs.map((b) => [b.id, b]));
    setList({ ...list, docs: ids.map((id) => byId.get(id)!) });
    try {
      setList(await ownerApi.reorderBanners(ids));
      flash(t('banners.reordered'));
    } catch (err) {
      setList(before);
      if (err instanceof ApiError && err.status === 409) {
        flash(t('banners.changedElsewhere'));
        await load();
      } else {
        setError(errorMessage(err, t('common.somethingWrong')));
      }
    }
  };

  const move = (index: number, delta: number) => {
    const ids = docs.map((b) => b.id);
    const to = index + delta;
    if (to < 0 || to >= ids.length) return;
    [ids[index], ids[to]] = [ids[to], ids[index]];
    void saveOrder(ids);
  };

  const dropOn = (targetId: string) => {
    if (!dragId || dragId === targetId) return;
    const ids = docs.map((b) => b.id).filter((id) => id !== dragId);
    ids.splice(ids.indexOf(targetId) + (docs.findIndex((b) => b.id === dragId) < docs.findIndex((b) => b.id === targetId) ? 1 : 0), 0, dragId);
    setDragId(null);
    void saveOrder(ids);
  };

  const toggle = async (b: Banner) => {
    setBusy(true);
    setError('');
    try {
      await ownerApi.updateBanner(b.id, { active: !b.active });
      await load();
    } catch (err) {
      setError(errorMessage(err, t('common.somethingWrong')));
    } finally {
      setBusy(false);
    }
  };

  const remove = async () => {
    if (!deleting) return;
    setBusy(true);
    try {
      await ownerApi.deleteBanner(deleting.id);
      flash(t('banners.deleted'));
      setDeleting(null);
      await load();
    } catch (err) {
      setError(errorMessage(err, t('common.somethingWrong')));
    } finally {
      setBusy(false);
    }
  };

  const when = (b: Banner) => {
    const locale = intlLocale(lang);
    if (b.startsAt && b.endsAt) return `${formatTashkent(b.startsAt, locale)} – ${formatTashkent(b.endsAt, locale)}`;
    if (b.startsAt) return t('banners.from', { date: formatTashkent(b.startsAt, locale) });
    if (b.endsAt) return t('banners.until', { date: formatTashkent(b.endsAt, locale) });
    return t('banners.noEnd');
  };

  if (!list && !error) return <p className="ow-shop-loading text-muted">{t('common.loading')}</p>;

  return (
    <div className="ow-shop">
      <div className="ow-shop-toolbar">
        <div className="bn-summary">
          <strong>{t('banners.liveNow', { n: liveCount })}</strong>
          <span className="text-muted fs-13">{t('banners.onLimit', { on: onCount, max: maxActive })}</span>
        </div>
        <button className="btn btn-primary ml-auto" onClick={() => setEditing('new')} disabled={docs.length >= (list?.max ?? 50)}>
          <Plus weight="bold" /> {t('banners.add')}
        </button>
      </div>

      {error && (
        <p className="form-error" role="alert">
          {error}
        </p>
      )}
      {atLimit && <p className="ow-shop-note text-muted">{t('banners.limitReached', { max: maxActive })}</p>}

      {docs.length === 0 ? (
        <div className="ow-shop-empty">
          <Images />
          <h3>{t('banners.emptyTitle')}</h3>
          <p className="text-muted">{t('banners.emptyText')}</p>
          <p className="text-muted fs-12" style={{ marginTop: 8 }}>
            {t('banners.specs')}
          </p>
          <button className="btn btn-primary" style={{ marginTop: 16 }} onClick={() => setEditing('new')}>
            <Plus weight="bold" /> {t('banners.add')}
          </button>
        </div>
      ) : (
        <div className="bn-layout">
          <ol className="bn-list">
            {docs.map((b, i) => (
              <li
                key={b.id}
                className={`bn-row${dragId === b.id ? ' is-dragging' : ''}${b.state !== 'active' ? ' is-muted' : ''}`}
                draggable
                onDragStart={() => setDragId(b.id)}
                onDragEnd={() => setDragId(null)}
                onDragOver={(e) => e.preventDefault()}
                onDrop={() => dropOn(b.id)}
              >
                <span className="bn-grip" title={t('banners.dragHint')} aria-hidden>
                  <DotsSixVertical weight="bold" />
                </span>
                <img className="bn-thumb" src={b.image} alt={b.alt || ''} loading="lazy" />
                <div className="bn-meta">
                  <div className="bn-tags">
                    <span className={`tag ${STATE_TAG[b.state]}`} title={b.state === 'nowhere' ? t('banners.nowhereHint') : undefined}>
                      {t(`banners.state.${b.state}`)}
                    </span>
                    {BANNER_LANGS.filter((l) => b.images[l]).map((l) => (
                      <span key={l} className="tag tag-neutral">
                        {l.toUpperCase()}
                      </span>
                    ))}
                  </div>
                  <div className="fs-13">{when(b)}</div>
                  <div className="text-muted fs-12" title={b.branchIds.map(branchName).join(', ')}>
                    {b.branchIds.length === 0 ? t('banners.allBranches') : t('banners.someBranches', { n: b.branchIds.length })}
                  </div>
                </div>
                <div className="bn-actions">
                  <label className="bn-switch" title={b.active ? t('banners.switchOff') : t('banners.switchOn')}>
                    <input
                      type="checkbox"
                      checked={b.active}
                      disabled={busy || (!b.active && atLimit)}
                      onChange={() => void toggle(b)}
                      aria-label={b.active ? t('banners.switchOff') : t('banners.switchOn')}
                    />
                    <span aria-hidden />
                  </label>
                  <button className="btn btn-ghost btn-icon" onClick={() => move(i, -1)} disabled={i === 0} title={t('banners.moveUp')} aria-label={t('banners.moveUp')}>
                    <ArrowUp />
                  </button>
                  <button className="btn btn-ghost btn-icon" onClick={() => move(i, 1)} disabled={i === docs.length - 1} title={t('banners.moveDown')} aria-label={t('banners.moveDown')}>
                    <ArrowDown />
                  </button>
                  <button className="btn btn-ghost btn-icon" onClick={() => setEditing(b)} title={t('common.edit')} aria-label={t('common.edit')}>
                    <PencilSimple />
                  </button>
                  <button className="btn btn-ghost btn-icon bn-delete" onClick={() => setDeleting(b)} title={t('common.remove')} aria-label={t('common.remove')}>
                    <Trash />
                  </button>
                </div>
              </li>
            ))}
          </ol>

          <AppPreview banners={docs} maxActive={maxActive} />
        </div>
      )}

      {editing && (
        <BannerDialog
          banner={editing === 'new' ? null : editing}
          minWidth={list?.minWidth ?? 1000}
          minHeight={list?.minHeight ?? 500}
          onClose={() => setEditing(null)}
          onSaved={() => void load()}
        />
      )}

      {deleting && (
        <div className="dialog-backdrop" onClick={() => !busy && setDeleting(null)}>
          <div className="dialog" role="alertdialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ margin: 0 }}>{t('banners.deleteTitle')}</h3>
            <img className="bn-thumb is-wide" src={deleting.image} alt="" />
            <p className="text-muted" style={{ margin: 0 }}>
              {t('banners.deleteText')}
            </p>
            <div className="au-actions">
              <button className="btn btn-secondary" onClick={() => setDeleting(null)} disabled={busy}>
                {t('common.cancel')}
              </button>
              <button className="btn btn-danger" onClick={() => void remove()} disabled={busy}>
                {t('common.remove')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

/**
 * What a customer sees, by branch and language — the same rule the app list
 * uses on the server: live banners, for every branch or that one, in order.
 */
function AppPreview({ banners, maxActive }: { banners: Banner[]; maxActive: number }) {
  const { branches } = useOwner();
  const { t, lang } = useT();
  const [branchId, setBranchId] = useState('');
  const [previewLang, setPreviewLang] = useState<BannerLang>(lang);
  const [index, setIndex] = useState(0);

  const shown = useMemo(
    () =>
      banners
        .filter((b) => b.state === 'active' && (b.branchIds.length === 0 || (branchId !== '' && b.branchIds.includes(branchId))))
        .slice(0, maxActive),
    [banners, branchId, maxActive]
  );
  const current = shown[Math.min(index, shown.length - 1)];

  useEffect(() => setIndex(0), [branchId, shown.length]);

  return (
    <aside className="bn-preview">
      <div className="card-kicker">{t('banners.preview')}</div>
      <div className="bn-preview-controls">
        <select className="input" value={branchId} onChange={(e) => setBranchId(e.target.value)} aria-label={t('banners.previewFor')}>
          <option value="">{t('banners.noBranch')}</option>
          {branches.map((b) => (
            <option key={b.id} value={b.id}>
              {b.name}
            </option>
          ))}
        </select>
        <div className="lang-switch" role="group">
          {BANNER_LANGS.map((l) => (
            <button key={l} type="button" className={l === previewLang ? 'is-active' : undefined} onClick={() => setPreviewLang(l)}>
              {l.toUpperCase()}
            </button>
          ))}
        </div>
      </div>
      <div className="bn-phone">
        {current ? (
          <>
            <button type="button" className="bn-slide" onClick={() => setIndex((i) => (i + 1) % shown.length)}>
              <img src={current.images[previewLang] || current.image} alt={current.alt || ''} />
            </button>
            {shown.length > 1 && (
              <div className="bn-dots">
                {shown.map((b, i) => (
                  <button key={b.id} type="button" className={i === index ? 'is-on' : undefined} onClick={() => setIndex(i)} aria-label={`${i + 1} / ${shown.length}`} />
                ))}
              </div>
            )}
          </>
        ) : (
          <p className="text-muted fs-13 bn-preview-none">{t('banners.previewNone')}</p>
        )}
      </div>
    </aside>
  );
}
