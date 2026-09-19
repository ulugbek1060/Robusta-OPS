import { useState } from 'react';
import { X, PencilSimple, TrashSimple, Image as ImageIcon, Storefront } from '@phosphor-icons/react';
import { useOwner } from './OwnerContext';
import { useUi } from '../../state/UiContext';
import { usd } from '../../lib/format';
import type { MenuItem } from '../../types/menuItem';

function Row({ label, value }: { label: string; value: string | null }) {
  if (!value) return null;
  return (
    <div style={{ display: 'flex', justifyContent: 'space-between', gap: 12, fontSize: 13 }}>
      <span className="text-muted">{label}</span>
      <span style={{ textAlign: 'right' }}>{value}</span>
    </div>
  );
}

/** The item's full record, opened by clicking its card. */
export default function OwnerMenuDetail({
  item,
  onClose,
  onEdit,
}: {
  item: MenuItem;
  onClose: () => void;
  onEdit: (item: MenuItem) => void;
}) {
  const { branches, updateMenuItem, deleteMenuItem } = useOwner();
  const { flash } = useUi();
  const [confirming, setConfirming] = useState(false);
  const [busy, setBusy] = useState(false);

  const toggle = async () => {
    setBusy(true);
    try {
      await updateMenuItem(item.id, { available: !item.available });
    } finally {
      setBusy(false);
    }
  };

  const remove = async () => {
    await deleteMenuItem(item.id);
    setConfirming(false);
    flash(`${item.name} removed from the menu`);
    onClose();
  };

  const ingredients = item.ingredients ?? [];

  return (
    <aside className="ow-detail">
      <div style={{ display: 'flex', alignItems: 'flex-start', gap: 10, marginBottom: 14 }}>
        <div style={{ minWidth: 0 }}>
          <div className="text-muted" style={{ fontSize: 11, letterSpacing: '0.09em', textTransform: 'uppercase' }}>
            Menu item
          </div>
          <div style={{ fontFamily: 'var(--font-heading)', fontSize: 19 }}>{item.name}</div>
        </div>
        <button className="btn btn-ghost btn-icon" onClick={onClose} style={{ marginLeft: 'auto' }} title="Close">
          <X />
        </button>
      </div>

      <div
        style={{
          height: 168,
          borderRadius: 'var(--radius-md)',
          background: 'var(--color-neutral-900)',
          display: 'grid',
          placeItems: 'center',
          overflow: 'hidden',
          marginBottom: 16,
        }}
      >
        {item.imageUrl ? (
          <img src={item.imageUrl} alt={item.name} style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
        ) : (
          <div className="text-muted" style={{ display: 'grid', justifyItems: 'center', gap: 6, fontSize: 12 }}>
            <ImageIcon style={{ fontSize: 26, opacity: 0.5 }} />
            No photo yet
          </div>
        )}
      </div>

      <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 14, flexWrap: 'wrap' }}>
        <span style={{ fontFamily: 'var(--font-heading)', fontSize: 22 }}>{usd(item.price)}</span>
        <span className="tag tag-neutral">{item.category}</span>
        <button className={`tag ${item.available ? 'tag-teal' : 'tag-danger'}`} style={{ cursor: 'pointer', border: 0 }} onClick={toggle} disabled={busy}>
          {item.available ? 'Available' : 'Unavailable'}
        </button>
      </div>

      {item.description && (
        <p style={{ fontSize: 13, margin: '0 0 16px' }}>{item.description}</p>
      )}

      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15, marginBottom: 8 }}>Details</div>
      <div style={{ display: 'grid', gap: 7, marginBottom: 18 }}>
        <Row label="Roast" value={item.roast || null} />
        <Row label="Origin" value={item.origin || null} />
        <Row label="Caffeine" value={typeof item.caffeineMg === 'number' ? `${item.caffeineMg} mg` : null} />
        <Row label="Calories" value={typeof item.calories === 'number' ? `${item.calories} kcal` : null} />
        <Row label="Prep time" value={typeof item.prepMinutes === 'number' ? `${item.prepMinutes} min` : null} />
        {!item.roast && !item.origin && item.caffeineMg == null && item.calories == null && item.prepMinutes == null && (
          <div className="text-muted" style={{ fontSize: 13 }}>
            Nothing recorded yet.
          </div>
        )}
      </div>

      <div style={{ fontFamily: 'var(--font-heading)', fontSize: 15, marginBottom: 8 }}>
        Ingredients {ingredients.length > 0 && <span className="text-muted" style={{ fontSize: 13 }}>({ingredients.length})</span>}
      </div>
      <div style={{ display: 'grid', gap: 6, marginBottom: 18 }}>
        {ingredients.map((ing, i) => (
          <div key={`${ing.name}-${i}`} style={{ display: 'flex', justifyContent: 'space-between', gap: 12, fontSize: 13 }}>
            <span>{ing.name}</span>
            {ing.amount && <span className="text-muted" style={{ whiteSpace: 'nowrap' }}>{ing.amount}</span>}
          </div>
        ))}
        {ingredients.length === 0 && (
          <div className="text-muted" style={{ fontSize: 13 }}>
            No ingredients listed.
          </div>
        )}
      </div>

      <div
        className="text-muted"
        style={{ display: 'flex', alignItems: 'center', gap: 7, fontSize: 12, marginBottom: 16 }}
      >
        <Storefront style={{ flexShrink: 0 }} />
        Served at all {branches.length} branch{branches.length === 1 ? '' : 'es'}
      </div>

      <div style={{ display: 'flex', gap: 8 }}>
        <button className="btn btn-primary" onClick={() => onEdit(item)} style={{ gap: 5 }}>
          <PencilSimple /> Edit
        </button>
        <button className="btn btn-ghost" onClick={() => setConfirming(true)} style={{ gap: 5, marginLeft: 'auto' }}>
          <TrashSimple /> Remove
        </button>
      </div>

      {confirming && (
        <div className="dialog-backdrop" onClick={() => setConfirming(false)}>
          <div className="dialog" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ fontSize: 19, margin: 0 }}>Remove {item.name}?</h3>
            <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
              It disappears from the menu at every branch, and its photo is deleted. Tickets that already include it keep their own copy of
              the name and price, so order history is unaffected.
            </p>
            <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 4 }}>
              <button className="btn btn-secondary" onClick={() => setConfirming(false)}>
                Cancel
              </button>
              <button className="btn btn-primary" onClick={remove}>
                Remove
              </button>
            </div>
          </div>
        </div>
      )}
    </aside>
  );
}
