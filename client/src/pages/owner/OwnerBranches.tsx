import { useState } from 'react';
import { Plus, PencilSimple, ArrowRight, Archive, MapPin, ArrowSquareOut, Tag, Eye, EyeSlash } from '@phosphor-icons/react';
import { useOwner } from './OwnerContext';
import { useUi } from '../../state/UiContext';
import { formatCoords, hasLocation, mapsUrl } from '../../lib/geo';
import BranchFormDialog from './BranchFormDialog';
import BranchMenuPage from './BranchMenuPage';
import { BranchLogo } from '../../components/BranchLogo';
import { isActiveBranch, type Branch } from '../../types/branch';
import { errorMessage } from '../../lib/http';
import { useT } from '../../i18n/I18nContext';

export default function OwnerBranches({ onOpenBranch }: { onOpenBranch: (b: Branch) => void }) {
  const { branches, workers, loading, archiveBranch, updateBranch } = useOwner();
  const [busyId, setBusyId] = useState<string | null>(null);
  const { flash } = useUi();
  const { t } = useT();
  const [editing, setEditing] = useState<Branch | null>(null);
  const [creating, setCreating] = useState(false);
  const [confirming, setConfirming] = useState<Branch | null>(null);
  const [pricing, setPricing] = useState<Branch | null>(null);

  const staffCount = (branchId: string) => workers.filter((w) => w.branchId === branchId && w.active).length;

  const archive = async (branch: Branch) => {
    await archiveBranch(branch.id);
    setConfirming(null);
    flash(t('branches.closedFlash', { name: branch.name }));
  };

  /** Shows or hides the branch in the customer app; staff keep working either way. */
  const toggleActive = async (branch: Branch) => {
    const next = !isActiveBranch(branch);
    setBusyId(branch.id);
    try {
      await updateBranch(branch.id, { active: next });
      flash(next ? t('branches.activatedFlash', { name: branch.name }) : t('branches.deactivatedFlash', { name: branch.name }));
    } catch (err) {
      flash(errorMessage(err, t('common.somethingWrong')));
    } finally {
      setBusyId(null);
    }
  };

  if (pricing) {
    // Kept in step with the list, so a rename shows here too.
    const current = branches.find((b) => b.id === pricing.id) ?? pricing;
    return <BranchMenuPage branch={current} onBack={() => setPricing(null)} />;
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
        <button className="btn btn-primary" onClick={() => setCreating(true)} style={{ gap: 6 }}>
          <Plus /> {t('branches.add')}
        </button>
      </div>

      {loading && branches.length === 0 && (
        <div className="text-muted" style={{ padding: '40px 0', textAlign: 'center' }}>
          {t('common.loading')}
        </div>
      )}

      {!loading && branches.length === 0 && (
        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 32, boxShadow: 'var(--shadow-sm)', textAlign: 'center' }}>
          <h3 style={{ fontSize: 18, margin: '0 0 6px' }}>{t('overview.noBranches')}</h3>
          <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
            {t('branches.emptyHint')}
          </p>
        </div>
      )}

      <div className="ad-kpi">
        {branches.map((b) => (
          <div key={b.id} style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 20, boxShadow: 'var(--shadow-sm)', display: 'flex', flexDirection: 'column', gap: 12, overflow: 'hidden', opacity: isActiveBranch(b) ? 1 : 0.7 }}>
            {/* Background photo across the top, the logo overlapping its lower edge. */}
            <div style={{ margin: '-20px -20px 0', position: 'relative', marginBottom: 18 }}>
              <div style={{ aspectRatio: '16 / 6', background: b.coverUrl ? `center / cover no-repeat url("${b.coverUrl}")` : 'linear-gradient(135deg, var(--color-accent-100), var(--color-neutral-900))' }} />
              <BranchLogo branch={b} size={52} style={{ position: 'absolute', left: 20, bottom: -22, border: '3px solid var(--color-surface)' }} />
            </div>
            <div style={{ display: 'flex', alignItems: 'flex-start', gap: 10 }}>
              <div style={{ minWidth: 0 }}>
                <h3 style={{ fontSize: 18, margin: '0 0 3px' }}>{b.name}</h3>
                <div className="text-muted" style={{ fontSize: 13 }}>
                  {b.address || t('branches.noAddress')}
                </div>
                {b.bio && (
                  <p style={{ fontSize: 13, margin: '6px 0 0', display: '-webkit-box', WebkitLineClamp: 2, WebkitBoxOrient: 'vertical', overflow: 'hidden' }}>{b.bio}</p>
                )}
              </div>
              <div style={{ marginLeft: 'auto', flexShrink: 0, display: 'flex', flexDirection: 'column', alignItems: 'flex-end', gap: 4 }}>
                <span className={`tag ${b.isOpen ? 'tag-teal' : 'tag-neutral'}`}>{b.isOpen ? t('common.isOpen') : t('common.isClosed')}</span>
                {!isActiveBranch(b) && (
                  <span className="tag tag-danger" title={t('branches.inactiveHint')}>
                    {t('branches.inactive')}
                  </span>
                )}
              </div>
            </div>

            {/* Location — a coordinate pair, with a link out to a map. */}
            {hasLocation(b) ? (
              <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap', fontSize: 13 }}>
                <MapPin weight="fill" style={{ color: 'var(--color-accent)', fontSize: 15, flexShrink: 0 }} />
                <span style={{ fontVariantNumeric: 'tabular-nums' }}>{formatCoords(b.lat, b.lng)}</span>
                <a
                  href={mapsUrl(b.lat, b.lng)}
                  target="_blank"
                  rel="noreferrer noopener"
                  className="btn btn-ghost"
                  style={{ gap: 4, padding: '0 4px', fontSize: 13 }}
                >
                  {t('branches.openMaps')} <ArrowSquareOut />
                </a>
              </div>
            ) : (
              <div className="text-muted" style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13 }}>
                <MapPin style={{ fontSize: 15, flexShrink: 0, opacity: 0.6 }} />
                {t('branches.noLocation')}
              </div>
            )}

            <div style={{ display: 'flex', gap: 18, fontSize: 13 }}>
              <div>
                <div className="text-muted" style={{ fontSize: 11, textTransform: 'uppercase', letterSpacing: '0.08em' }}>
                  {t('branches.hours')}
                </div>
                {b.opensAt}–{b.closesAt}
              </div>
              <div>
                <div className="text-muted" style={{ fontSize: 11, textTransform: 'uppercase', letterSpacing: '0.08em' }}>
                  {t('col.staff')}
                </div>
                {staffCount(b.id)}
              </div>
              {b.phone && (
                <div style={{ minWidth: 0 }}>
                  <div className="text-muted" style={{ fontSize: 11, textTransform: 'uppercase', letterSpacing: '0.08em' }}>
                    {t('col.phone')}
                  </div>
                  {b.phone}
                </div>
              )}
            </div>

            <div style={{ display: 'flex', gap: 6, marginTop: 'auto', flexWrap: 'wrap' }}>
              <button className="btn btn-primary" onClick={() => onOpenBranch(b)} style={{ gap: 5 }}>
                {t('branches.openPanel')} <ArrowRight />
              </button>
              <button className="btn btn-secondary" onClick={() => setPricing(b)} style={{ gap: 5 }}>
                <Tag /> {t('branchMenu.open')}
              </button>
              <button className="btn btn-secondary" onClick={() => setEditing(b)} style={{ gap: 5 }}>
                <PencilSimple /> {t('common.edit')}
              </button>
              <button
                className="btn btn-secondary"
                onClick={() => toggleActive(b)}
                disabled={busyId === b.id}
                style={{ gap: 5 }}
                title={isActiveBranch(b) ? t('branches.deactivateTitle') : t('branches.activateTitle')}
              >
                {isActiveBranch(b) ? <EyeSlash /> : <Eye />} {isActiveBranch(b) ? t('branches.deactivate') : t('branches.activate')}
              </button>
              <button className="btn btn-ghost" onClick={() => setConfirming(b)} style={{ gap: 5, marginLeft: 'auto' }} title={t('branches.closeTitle')}>
                <Archive />
              </button>
            </div>
          </div>
        ))}
      </div>

      {(creating || editing) && <BranchFormDialog branch={editing} onClose={() => { setCreating(false); setEditing(null); }} />}

      {confirming && (
        <div className="dialog-backdrop" onClick={() => setConfirming(null)}>
          <div className="dialog" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ fontSize: 19, margin: 0 }}>{t('branches.confirmTitle', { name: confirming.name })}</h3>
            <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
              {t('branches.confirmBody', { n: staffCount(confirming.id) })}
            </p>
            <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 4 }}>
              <button className="btn btn-secondary" onClick={() => setConfirming(null)}>
                {t('common.cancel')}
              </button>
              <button className="btn btn-primary" onClick={() => archive(confirming)}>
                {t('branches.closeBtn')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
