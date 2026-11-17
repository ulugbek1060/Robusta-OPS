import { useCallback, useEffect, useMemo, useState } from 'react';
import { ArrowLeft, ArrowCounterClockwise, Copy, MagnifyingGlass } from '@phosphor-icons/react';
import { ownerApi } from '../../lib/ownerApi';
import { errorMessage } from '../../lib/http';
import { sum } from '../../lib/format';
import { useUi } from '../../state/UiContext';
import { useT } from '../../i18n/I18nContext';
import { useOwner } from './OwnerContext';
import { BranchLogo } from '../../components/BranchLogo';
import { MENU_CATEGORIES, type MenuCategory } from '../../types/menuItem';
import type { Branch } from '../../types/branch';
import { TopSellers } from '../../components/TopSellers';
import type { BranchMenuPatch, BranchMenuRow, BranchMenuSize } from '../../types/branchMenu';

/**
 * One branch's "Menu & prices": every chain item, whether this branch sells it,
 * and its own price per size. An empty price box means the chain price, shown
 * greyed as the placeholder. Each change saves on its own.
 */
export default function BranchMenuPage({ branch, onBack }: { branch: Branch; onBack: () => void }) {
  const { t } = useT();
  const { flash } = useUi();
  const { branches } = useOwner();
  const [rows, setRows] = useState<BranchMenuRow[] | null>(null);
  const [loadError, setLoadError] = useState('');
  const [q, setQ] = useState('');
  const [category, setCategory] = useState<MenuCategory | ''>('');
  const [changedOnly, setChangedOnly] = useState(false);
  const [copyFrom, setCopyFrom] = useState('');
  const [confirmCopy, setConfirmCopy] = useState(false);

  const load = useCallback(async () => {
    try {
      setRows((await ownerApi.branchMenu(branch.id, { all: true })).docs);
      setLoadError('');
    } catch (err) {
      setLoadError(errorMessage(err, t('branchMenu.loadFailed')));
    }
  }, [branch.id, t]);

  useEffect(() => {
    void load();
  }, [load]);

  const replace = (row: BranchMenuRow) => setRows((list) => list?.map((r) => (r.id === row.id ? row : r)) ?? list);

  const shown = useMemo(() => {
    const term = q.trim().toLowerCase();
    return (rows ?? []).filter(
      (r) => (!category || r.category === category) && (!changedOnly || r.overridden) && (!term || r.name.toLowerCase().includes(term))
    );
  }, [rows, q, category, changedOnly]);

  const others = branches.filter((b) => b.id !== branch.id && !b.archived);
  const changedCount = rows?.filter((r) => r.overridden).length ?? 0;

  const copy = async () => {
    const source = others.find((b) => b.id === copyFrom);
    if (!source) return;
    try {
      await ownerApi.copyBranchMenu(branch.id, source.id);
      flash(t('branchMenu.copied', { name: source.name }));
      setConfirmCopy(false);
      setCopyFrom('');
      await load();
    } catch (err) {
      flash(errorMessage(err, t('branchMenu.saveFailed')));
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 12, flexWrap: 'wrap' }}>
        <button className="btn btn-ghost" onClick={onBack} style={{ gap: 5 }}>
          <ArrowLeft /> {t('branchMenu.back')}
        </button>
        <BranchLogo branch={branch} size={36} />
        <div style={{ minWidth: 0 }}>
          <h2 style={{ fontSize: 20, margin: 0 }}>{t('branchMenu.title', { name: branch.name })}</h2>
          <div className="text-muted" style={{ fontSize: 13 }}>
            {t('branchMenu.subtitle')}
          </div>
        </div>
        {others.length > 0 && (
          <div style={{ display: 'flex', gap: 6, marginLeft: 'auto', alignItems: 'center' }}>
            <select className="input" value={copyFrom} onChange={(e) => setCopyFrom(e.target.value)} aria-label={t('branchMenu.copyFrom')} style={{ width: 'auto' }}>
              <option value="">{t('branchMenu.copyFrom')}</option>
              {others.map((b) => (
                <option key={b.id} value={b.id}>
                  {b.name}
                </option>
              ))}
            </select>
            <button className="btn btn-secondary" disabled={!copyFrom} onClick={() => setConfirmCopy(true)} style={{ gap: 5 }}>
              <Copy /> {t('branchMenu.copy')}
            </button>
          </div>
        )}
      </div>

      {/* What sells best here — what the app shows under this branch. */}
      <TopSellers branchId={branch.id} />

      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
        <div style={{ position: 'relative', flex: '1 1 220px', maxWidth: 320 }}>
          <MagnifyingGlass style={{ position: 'absolute', left: 10, top: '50%', transform: 'translateY(-50%)', opacity: 0.5 }} />
          <input className="input" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('branchMenu.search')} style={{ paddingLeft: 30 }} />
        </div>
        <div style={{ display: 'flex', gap: 4, flexWrap: 'wrap' }}>
          {(['', ...MENU_CATEGORIES] as const).map((c) => (
            <button key={c || 'all'} className={`tag ${category === c ? 'tag-teal' : 'tag-neutral'}`} style={{ border: 0, cursor: 'pointer' }} onClick={() => setCategory(c)}>
              {c ? t(`category.${c}`) : t('branchMenu.all')}
            </button>
          ))}
        </div>
        <label className="radio" style={{ marginLeft: 'auto' }}>
          <input type="checkbox" checked={changedOnly} onChange={(e) => setChangedOnly(e.target.checked)} />
          {t('branchMenu.onlyChanged', { n: changedCount })}
        </label>
      </div>

      {loadError && <div style={{ color: 'var(--color-accent-300)', fontSize: 14 }}>{loadError}</div>}
      {!rows && !loadError && (
        <div className="text-muted" style={{ padding: '40px 0', textAlign: 'center' }}>
          {t('common.loading')}
        </div>
      )}

      {rows && (
        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)', overflow: 'hidden' }}>
          {shown.length === 0 && (
            <div className="text-muted" style={{ padding: 24, textAlign: 'center', fontSize: 14 }}>
              {changedOnly ? t('branchMenu.noneChanged') : t('branchMenu.noneFound')}
            </div>
          )}
          {shown.map((row) => (
            <BranchMenuLine key={row.id} branchId={branch.id} row={row} onSaved={replace} />
          ))}
        </div>
      )}

      {confirmCopy && (
        <div className="dialog-backdrop" onClick={() => setConfirmCopy(false)}>
          <div className="dialog" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ fontSize: 19, margin: 0 }}>{t('branchMenu.copyTitle', { name: others.find((b) => b.id === copyFrom)?.name ?? '' })}</h3>
            <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
              {t('branchMenu.copyBody', { name: branch.name })}
            </p>
            <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 4 }}>
              <button className="btn btn-secondary" onClick={() => setConfirmCopy(false)}>
                {t('common.cancel')}
              </button>
              <button className="btn btn-primary" onClick={() => void copy()}>
                {t('branchMenu.copy')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

/** A price box: the branch's own price, or empty for the chain's (shown as the placeholder). */
function PriceBox({
  value,
  chain,
  label,
  disabled,
  onCommit,
}: {
  value: number | null;
  chain: number;
  label: string;
  disabled?: boolean;
  onCommit: (price: number | null) => void;
}) {
  const [text, setText] = useState(value === null ? '' : String(value));
  useEffect(() => setText(value === null ? '' : String(value)), [value]);

  const commit = () => {
    const trimmed = text.trim();
    const next = trimmed === '' ? null : Number(trimmed);
    if (next !== null && !(Number.isFinite(next) && next > 0)) {
      setText(value === null ? '' : String(value));
      return;
    }
    // Typing the chain price is the same as no price of its own.
    const normalized = next === chain ? null : next;
    if (normalized !== value) onCommit(normalized);
    else setText(value === null ? '' : String(value));
  };

  const own = value !== null;
  return (
    <input
      className="input"
      type="number"
      min="0"
      step="500"
      value={text}
      disabled={disabled}
      placeholder={String(chain)}
      aria-label={label}
      title={label}
      onChange={(e) => setText(e.target.value)}
      onBlur={commit}
      onKeyDown={(e) => e.key === 'Enter' && (e.currentTarget as HTMLInputElement).blur()}
      style={{
        width: 104,
        fontVariantNumeric: 'tabular-nums',
        ...(own ? { borderColor: 'var(--color-accent)', boxShadow: '0 0 0 1px var(--color-accent)' } : {}),
      }}
    />
  );
}

function BranchMenuLine({ branchId, row, onSaved }: { branchId: string; row: BranchMenuRow; onSaved: (row: BranchMenuRow) => void }) {
  const { t } = useT();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [saved, setSaved] = useState(false);

  useEffect(() => {
    if (!saved) return;
    const id = setTimeout(() => setSaved(false), 1500);
    return () => clearTimeout(id);
  }, [saved]);

  const run = async (call: () => Promise<BranchMenuRow>) => {
    setBusy(true);
    setError('');
    try {
      onSaved(await call());
      setSaved(true);
    } catch (err) {
      setError(errorMessage(err, t('branchMenu.saveFailed')));
    } finally {
      setBusy(false);
    }
  };
  const patch = (body: BranchMenuPatch) => run(() => ownerApi.updateBranchMenuItem(branchId, row.id, body));
  const reset = () => run(() => ownerApi.resetBranchMenuItem(branchId, row.id));

  const chainSizes = row.sizes.filter((s) => s.chainEnabled);
  const offByBranch = row.branchAvailable === false;
  const sellsHere = row.listed && row.available && !offByBranch;

  return (
    <div style={{ display: 'flex', gap: 14, alignItems: 'center', padding: '12px 16px', borderTop: '1px solid var(--color-divider)', flexWrap: 'wrap', opacity: row.available ? 1 : 0.6 }}>
      <label className="radio" style={{ gap: 10, minWidth: 200, flex: '1 1 200px' }} title={row.listed ? t('branchMenu.stopSelling') : t('branchMenu.startSelling')}>
        <input type="checkbox" checked={row.listed} disabled={busy} onChange={(e) => void patch({ listed: e.target.checked })} />
        <span style={{ minWidth: 0 }}>
          <span style={{ display: 'block', fontSize: 14, textDecoration: row.listed ? 'none' : 'line-through' }}>{row.name}</span>
          <span className="text-muted" style={{ fontSize: 12 }}>
            {t(`category.${row.category}`)}
            {!row.available && ` · ${t('branchMenu.offChainWide')}`}
            {row.available && !row.listed && ` · ${t('branchMenu.notSoldHere')}`}
            {row.available && row.listed && offByBranch && ` · ${t('branchMenu.offByBranch')}`}
          </span>
        </span>
      </label>
      {row.available && row.listed && offByBranch && (
        <button className="btn btn-ghost" disabled={busy} onClick={() => void patch({ available: true })} style={{ fontSize: 12 }}>
          {t('branchMenu.turnOnHere')}
        </button>
      )}

      <div style={{ display: 'flex', gap: 12, flexWrap: 'wrap', alignItems: 'center', opacity: sellsHere ? 1 : 0.5 }}>
        {chainSizes.length === 0 ? (
          <PriceBox value={row.price} chain={row.chainPrice} label={t('branchMenu.priceLabel', { name: row.name })} disabled={busy} onCommit={(price) => void patch({ price })} />
        ) : (
          chainSizes.map((s) => <SizeCell key={s.id} size={s} busy={busy} onPatch={(p) => void patch({ sizes: [{ id: s.id, ...p }] })} />)
        )}
      </div>

      <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginLeft: 'auto', minWidth: 120, justifyContent: 'flex-end' }}>
        {error && <span style={{ fontSize: 12, color: 'var(--color-accent-300)' }}>{error}</span>}
        {saved && !error && (
          <span className="text-muted" style={{ fontSize: 12 }}>
            {t('branchMenu.saved')}
          </span>
        )}
        {row.overridden && (
          <button className="btn btn-ghost btn-icon" disabled={busy} onClick={() => void reset()} title={t('branchMenu.reset')} aria-label={t('branchMenu.reset')}>
            <ArrowCounterClockwise />
          </button>
        )}
      </div>
    </div>
  );
}

/** One size: a switch for whether the branch sells it, and its price here. */
function SizeCell({ size, busy, onPatch }: { size: BranchMenuSize; busy: boolean; onPatch: (p: { enabled?: boolean; price?: number | null }) => void }) {
  const { t } = useT();
  return (
    <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
      <button
        type="button"
        className={`tag ${size.enabled ? 'tag-teal' : 'tag-neutral'}`}
        style={{ border: 0, minWidth: 28, justifyContent: 'center', cursor: busy ? 'not-allowed' : 'pointer', textDecoration: size.enabled ? 'none' : 'line-through' }}
        disabled={busy}
        aria-pressed={size.enabled}
        title={size.enabled ? t('branchMenu.sizeOff', { size: size.label }) : t('branchMenu.sizeOn', { size: size.label })}
        onClick={() => onPatch({ enabled: !size.enabled })}
      >
        {size.label}
      </button>
      <PriceBox
        value={size.price}
        chain={size.chainPrice}
        label={t('branchMenu.sizePriceLabel', { size: size.label, chain: sum(size.chainPrice) })}
        disabled={busy || !size.enabled}
        onCommit={(price) => onPatch({ price })}
      />
    </div>
  );
}
