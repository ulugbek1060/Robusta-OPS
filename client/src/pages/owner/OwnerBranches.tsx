import { useState } from 'react';
import { Plus, PencilSimple, ArrowRight, Archive, MapPin, ArrowSquareOut } from '@phosphor-icons/react';
import { useOwner } from './OwnerContext';
import { useUi } from '../../state/UiContext';
import { formatCoords, hasLocation, mapsUrl } from '../../lib/geo';
import BranchFormDialog from './BranchFormDialog';
import type { Branch } from '../../types/branch';

export default function OwnerBranches({ onOpenBranch }: { onOpenBranch: (b: Branch) => void }) {
  const { branches, workers, loading, archiveBranch } = useOwner();
  const { flash } = useUi();
  const [editing, setEditing] = useState<Branch | null>(null);
  const [creating, setCreating] = useState(false);
  const [confirming, setConfirming] = useState<Branch | null>(null);

  const staffCount = (branchId: string) => workers.filter((w) => w.branchId === branchId && w.active).length;

  const archive = async (branch: Branch) => {
    await archiveBranch(branch.id);
    setConfirming(null);
    flash(`${branch.name} closed`);
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
        <button className="btn btn-primary" onClick={() => setCreating(true)} style={{ gap: 6 }}>
          <Plus /> Add branch
        </button>
      </div>

      {loading && branches.length === 0 && (
        <div className="text-muted" style={{ padding: '40px 0', textAlign: 'center' }}>
          Loading…
        </div>
      )}

      {!loading && branches.length === 0 && (
        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 32, boxShadow: 'var(--shadow-sm)', textAlign: 'center' }}>
          <h3 style={{ fontSize: 18, margin: '0 0 6px' }}>No branches yet</h3>
          <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
            Add a filial to start assigning staff to it.
          </p>
        </div>
      )}

      <div className="ad-kpi">
        {branches.map((b) => (
          <div key={b.id} style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 20, boxShadow: 'var(--shadow-sm)', display: 'flex', flexDirection: 'column', gap: 12 }}>
            <div style={{ display: 'flex', alignItems: 'flex-start', gap: 10 }}>
              <div style={{ minWidth: 0 }}>
                <h3 style={{ fontSize: 18, margin: '0 0 3px' }}>{b.name}</h3>
                <div className="text-muted" style={{ fontSize: 13 }}>
                  {b.address || 'No address set'}
                </div>
              </div>
              <span className={`tag ${b.isOpen ? 'tag-teal' : 'tag-neutral'}`} style={{ marginLeft: 'auto', flexShrink: 0 }}>
                {b.isOpen ? 'Open' : 'Closed'}
              </span>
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
                  Open in Maps <ArrowSquareOut />
                </a>
              </div>
            ) : (
              <div className="text-muted" style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13 }}>
                <MapPin style={{ fontSize: 15, flexShrink: 0, opacity: 0.6 }} />
                No location set
              </div>
            )}

            <div style={{ display: 'flex', gap: 18, fontSize: 13 }}>
              <div>
                <div className="text-muted" style={{ fontSize: 11, textTransform: 'uppercase', letterSpacing: '0.08em' }}>
                  Hours
                </div>
                {b.opensAt}–{b.closesAt}
              </div>
              <div>
                <div className="text-muted" style={{ fontSize: 11, textTransform: 'uppercase', letterSpacing: '0.08em' }}>
                  Staff
                </div>
                {staffCount(b.id)}
              </div>
              {b.phone && (
                <div style={{ minWidth: 0 }}>
                  <div className="text-muted" style={{ fontSize: 11, textTransform: 'uppercase', letterSpacing: '0.08em' }}>
                    Phone
                  </div>
                  {b.phone}
                </div>
              )}
            </div>

            <div style={{ display: 'flex', gap: 6, marginTop: 'auto', flexWrap: 'wrap' }}>
              <button className="btn btn-primary" onClick={() => onOpenBranch(b)} style={{ gap: 5 }}>
                Open panel <ArrowRight />
              </button>
              <button className="btn btn-secondary" onClick={() => setEditing(b)} style={{ gap: 5 }}>
                <PencilSimple /> Edit
              </button>
              <button className="btn btn-ghost" onClick={() => setConfirming(b)} style={{ gap: 5, marginLeft: 'auto' }} title="Close this branch">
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
            <h3 style={{ fontSize: 19, margin: 0 }}>Close {confirming.name}?</h3>
            <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
              Its tickets and loyalty history stay on file, but the branch disappears from the list and its {staffCount(confirming.id)} staff
              account{staffCount(confirming.id) === 1 ? '' : 's'} can no longer sign in.
            </p>
            <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 4 }}>
              <button className="btn btn-secondary" onClick={() => setConfirming(null)}>
                Cancel
              </button>
              <button className="btn btn-primary" onClick={() => archive(confirming)}>
                Close branch
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
