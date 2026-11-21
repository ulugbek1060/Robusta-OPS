import { useEffect, useRef, useState } from 'react';
import { Image as ImageIcon, Trash, Warning } from '@phosphor-icons/react';
import { ownerApi } from '../../lib/ownerApi';
import { errorMessage } from '../../lib/http';
import { useOwner } from './OwnerContext';
import { useUi } from '../../state/UiContext';
import { useT } from '../../i18n/I18nContext';
import { isActiveBranch } from '../../types/branch';
import { BANNER_LANGS, BANNER_RATIO, MAX_ALT, type Banner, type BannerFields, type BannerLang } from '../../types/banner';
import { fromTashkentInput, toTashkentInput } from './bannerTime';

const MAX_BYTES = 2 * 1024 * 1024;

/** A picture chosen in the form, measured in the browser before it is sent. */
type Picked = { file: File; url: string; width: number; height: number };
/** Per language: keep what is stored, upload a new one, or remove it. */
type LangPick = { kind: 'keep' } | { kind: 'new'; pick: Picked } | { kind: 'remove' };

function measure(file: File): Promise<Picked> {
  return new Promise((resolve, reject) => {
    const url = URL.createObjectURL(file);
    const img = new Image();
    img.onload = () => resolve({ file, url, width: img.naturalWidth, height: img.naturalHeight });
    img.onerror = () => {
      URL.revokeObjectURL(url);
      reject(new Error('unreadable'));
    };
    img.src = url;
  });
}

/** Off the 2:1 shape by more than a tenth: allowed, but the app will crop it. */
function offRatio(p: { width: number; height: number }): boolean {
  return Math.abs(p.width / p.height - BANNER_RATIO) / BANNER_RATIO > 0.1;
}

/**
 * Add a banner, or edit one (docs/banners.md §4). A new banner is created
 * together with its picture in one request; language pictures follow.
 */
export default function BannerDialog({
  banner,
  minWidth,
  minHeight,
  onClose,
  onSaved,
}: {
  banner: Banner | null;
  minWidth: number;
  minHeight: number;
  onClose: () => void;
  onSaved: () => void;
}) {
  const { branches } = useOwner();
  const { flash } = useUi();
  const { t } = useT();

  const [main, setMain] = useState<Picked | null>(null);
  const [langs, setLangs] = useState<Record<BannerLang, LangPick>>({ uz: { kind: 'keep' }, ru: { kind: 'keep' }, en: { kind: 'keep' } });
  const [allBranches, setAllBranches] = useState(!banner || banner.branchIds.length === 0);
  const [branchIds, setBranchIds] = useState<string[]>(banner?.branchIds ?? []);
  const [startsAt, setStartsAt] = useState(toTashkentInput(banner?.startsAt ?? null));
  const [endsAt, setEndsAt] = useState(toTashkentInput(banner?.endsAt ?? null));
  const [alt, setAlt] = useState(banner?.alt ?? '');
  const [active, setActive] = useState(banner?.active ?? true);
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);
  const mainInput = useRef<HTMLInputElement>(null);

  // Object URLs hold the file in memory until revoked.
  const urls = useRef(new Set<string>());
  useEffect(() => () => urls.current.forEach((u) => URL.revokeObjectURL(u)), []);

  const read = async (file: File | undefined): Promise<Picked | null> => {
    if (!file) return null;
    if (file.size > MAX_BYTES) {
      setError(t('menuForm.tooBig'));
      return null;
    }
    try {
      const p = await measure(file);
      urls.current.add(p.url);
      if (p.width < minWidth || p.height < minHeight) {
        setError(t('banners.form.tooSmall', { w: p.width, h: p.height, minW: minWidth, minH: minHeight }));
        return null;
      }
      setError('');
      return p;
    } catch {
      setError(t('common.somethingWrong'));
      return null;
    }
  };

  const shownMain = main?.url ?? banner?.image ?? '';
  const ratioWarning = main ? offRatio(main) : false;

  const startIso = fromTashkentInput(startsAt);
  const endIso = fromTashkentInput(endsAt);
  const datesBad = Boolean(startIso && endIso && endIso <= startIso);
  const endPast = Boolean(endIso && new Date(endIso) <= new Date());

  // The owner's list holds live branches only; any other id here is an archived one.
  const knownIds = new Set(branches.map((b) => b.id));
  const archivedIds = branchIds.filter((id) => !knownIds.has(id));

  const toggleBranch = (id: string) => setBranchIds((ids) => (ids.includes(id) ? ids.filter((x) => x !== id) : [...ids, id]));

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (saving) return;
    if (!banner && !main) {
      setError(t('banners.form.imageRequired'));
      return;
    }
    if (datesBad) {
      setError(t('banners.form.endBeforeStart'));
      return;
    }
    if (!allBranches && branchIds.length === 0) {
      setError(t('banners.form.chooseBranch'));
      return;
    }
    const fields: BannerFields = {
      active,
      startsAt: startIso,
      endsAt: endIso,
      branchIds: allBranches ? [] : branchIds,
      alt: alt.trim(),
    };
    setSaving(true);
    setError('');
    try {
      let id = banner?.id;
      if (!id) {
        id = (await ownerApi.createBanner(main!.file, fields)).id;
      } else {
        await ownerApi.updateBanner(id, fields);
        if (main) await ownerApi.setBannerImage(id, main.file);
      }
      for (const lang of BANNER_LANGS) {
        const pick = langs[lang];
        if (pick.kind === 'new') await ownerApi.setBannerImage(id, pick.pick.file, lang);
        if (pick.kind === 'remove' && banner?.images[lang]) await ownerApi.removeBannerImage(id, lang);
      }
      flash(banner ? t('banners.saved') : t('banners.added'));
      onSaved();
      onClose();
    } catch (err) {
      // Keep the dialog open with everything as typed, so nothing is lost.
      setError(errorMessage(err, t('banners.form.failed')));
      // A new banner may already exist even though a language picture failed.
      if (!banner) onSaved();
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="dialog-backdrop" onClick={onClose}>
      <form className="dialog bn-dialog" onClick={(e) => e.stopPropagation()} onSubmit={submit} aria-labelledby="bn-title">
        <h3 id="bn-title" style={{ margin: 0 }}>
          {banner ? t('banners.form.editTitle') : t('banners.form.newTitle')}
        </h3>

        <div className="field">
          <label>{t('banners.form.image')}</label>
          <button type="button" className={`bn-frame${shownMain ? '' : ' is-empty'}`} onClick={() => mainInput.current?.click()}>
            {shownMain ? <img src={shownMain} alt="" /> : <span><ImageIcon /> {t('banners.form.chooseImage')}</span>}
            {shownMain && <span className="bn-safe" aria-hidden />}
          </button>
          <input
            ref={mainInput}
            type="file"
            accept="image/jpeg,image/png,image/webp"
            hidden
            onChange={async (e) => {
              const p = await read(e.target.files?.[0]);
              e.target.value = '';
              if (p) setMain(p);
            }}
          />
          <div className="bn-image-row">
            <span className="text-muted fs-12">{t('banners.specs')}</span>
            {shownMain && (
              <button type="button" className="btn btn-secondary" onClick={() => mainInput.current?.click()}>
                {t('banners.form.replaceImage')}
              </button>
            )}
          </div>
          {ratioWarning && (
            <div className="bn-warn">
              <Warning weight="fill" /> {t('banners.form.badRatio')}
            </div>
          )}
          {shownMain && <div className="text-muted fs-12">{t('banners.form.safeZone')}</div>}
        </div>

        <details className="bn-langs" open={BANNER_LANGS.some((l) => banner?.images[l])}>
          <summary>{t('banners.form.langTitle')}</summary>
          <p className="text-muted fs-12">{t('banners.form.langHint')}</p>
          <div className="bn-lang-grid">
            {BANNER_LANGS.map((lang) => {
              const pick = langs[lang];
              const shown = pick.kind === 'new' ? pick.pick.url : pick.kind === 'remove' ? '' : banner?.images[lang] ?? '';
              return (
                <LangSlot
                  key={lang}
                  lang={lang}
                  shown={shown}
                  chooseLabel={t('banners.form.chooseImage')}
                  removeLabel={t('common.remove')}
                  onFile={async (file) => {
                    const p = await read(file);
                    if (p) setLangs((l) => ({ ...l, [lang]: { kind: 'new', pick: p } }));
                  }}
                  onRemove={() => setLangs((l) => ({ ...l, [lang]: banner?.images[lang] ? { kind: 'remove' } : { kind: 'keep' } }))}
                />
              );
            })}
          </div>
        </details>

        <fieldset className="bn-fieldset">
          <legend>{t('banners.form.branches')}</legend>
          <label className="radio">
            <input type="radio" checked={allBranches} onChange={() => setAllBranches(true)} /> {t('banners.allBranches')}
          </label>
          <label className="radio">
            <input type="radio" checked={!allBranches} onChange={() => setAllBranches(false)} /> {t('banners.form.someBranches')}
          </label>
          {!allBranches && (
            <div className="bn-branches">
              {branches.map((b) => (
                <label key={b.id} className="radio">
                  <input type="checkbox" checked={branchIds.includes(b.id)} onChange={() => toggleBranch(b.id)} />
                  <span>
                    {b.name}
                    {!isActiveBranch(b) && <span className="text-muted fs-12"> · {t('banners.form.hiddenBranch')}</span>}
                  </span>
                </label>
              ))}
              {archivedIds.map((id) => (
                <label key={id} className="radio text-muted">
                  <input type="checkbox" checked onChange={() => toggleBranch(id)} />
                  {t('banners.form.unknownBranch')} ({id})
                </label>
              ))}
            </div>
          )}
        </fieldset>

        <div className="ow-form-row">
          <div className="field">
            <label htmlFor="bn-start">{t('banners.form.starts')}</label>
            <input id="bn-start" className="input" type="datetime-local" value={startsAt} onChange={(e) => setStartsAt(e.target.value)} />
          </div>
          <div className="field">
            <label htmlFor="bn-end">{t('banners.form.ends')}</label>
            <input id="bn-end" className="input" type="datetime-local" value={endsAt} min={startsAt || undefined} onChange={(e) => setEndsAt(e.target.value)} />
          </div>
        </div>
        <div className="text-muted fs-12" style={{ marginTop: -4 }}>
          {t('banners.form.timeHint')}
        </div>
        {datesBad && <div className="form-error">{t('banners.form.endBeforeStart')}</div>}
        {!datesBad && endPast && (
          <div className="bn-warn">
            <Warning weight="fill" /> {t('banners.form.endPast')}
          </div>
        )}

        <div className="field">
          <label htmlFor="bn-alt">{t('banners.form.alt')}</label>
          <input id="bn-alt" className="input" value={alt} maxLength={MAX_ALT} onChange={(e) => setAlt(e.target.value)} />
          <div className="text-muted fs-12" style={{ marginTop: 4 }}>
            {t('banners.form.altHint')}
          </div>
        </div>

        <label className="radio">
          <input type="checkbox" checked={active} onChange={(e) => setActive(e.target.checked)} /> {t('banners.form.active')}
        </label>

        {error && (
          <div className="form-error" role="alert">
            {error}
          </div>
        )}

        <div className="au-actions">
          <button type="button" className="btn btn-secondary" onClick={onClose} disabled={saving}>
            {t('common.cancel')}
          </button>
          <button type="submit" className="btn btn-primary" disabled={saving}>
            {saving ? t('common.saving') : banner ? t('common.save') : t('banners.add')}
          </button>
        </div>
      </form>
    </div>
  );
}

function LangSlot({
  lang,
  shown,
  chooseLabel,
  removeLabel,
  onFile,
  onRemove,
}: {
  lang: BannerLang;
  shown: string;
  chooseLabel: string;
  removeLabel: string;
  onFile: (file: File | undefined) => void;
  onRemove: () => void;
}) {
  const input = useRef<HTMLInputElement>(null);
  return (
    <div className="bn-lang">
      <button type="button" className={`bn-frame is-small${shown ? '' : ' is-empty'}`} onClick={() => input.current?.click()} title={chooseLabel}>
        {shown ? <img src={shown} alt="" /> : <ImageIcon />}
        <span className="bn-lang-tag">{lang.toUpperCase()}</span>
      </button>
      <input
        ref={input}
        type="file"
        accept="image/jpeg,image/png,image/webp"
        hidden
        onChange={(e) => {
          onFile(e.target.files?.[0]);
          e.target.value = '';
        }}
      />
      {shown && (
        <button type="button" className="btn btn-ghost bn-lang-remove" onClick={onRemove} title={removeLabel} aria-label={`${removeLabel} ${lang.toUpperCase()}`}>
          <Trash />
        </button>
      )}
    </div>
  );
}
