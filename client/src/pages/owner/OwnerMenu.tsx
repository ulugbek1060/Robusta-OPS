import { useMemo, useState } from 'react';
import { Plus, Storefront, Fire, Drop, Clock, Coffee, Image as ImageIcon, ListDashes } from '@phosphor-icons/react';
import { useOwner } from './OwnerContext';
import { usd } from '../../lib/format';
import { MENU_CATEGORIES, type MenuItem } from '../../types/menuItem';
import OwnerMenuDialog from './OwnerMenuDialog';
import OwnerMenuDetail from './OwnerMenuDetail';

/** One detail chip, hidden when the value was never recorded. */
function Chip({ icon, value }: { icon: React.ReactNode; value: string | null }) {
  if (!value) return null;
  return (
    <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
      {icon}
      {value}
    </span>
  );
}

export default function OwnerMenu() {
  const { menu, branches, loading } = useOwner();
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [editing, setEditing] = useState<MenuItem | null>(null);
  const [creating, setCreating] = useState(false);
  const [category, setCategory] = useState('');
  const [q, setQ] = useState('');

  const rows = useMemo(() => {
    const term = q.toLowerCase().trim();
    return menu
      .filter((m) => !m.archived)
      .filter((m) => !category || m.category === category)
      .filter((m) => !term || `${m.name} ${m.category} ${m.origin ?? ''}`.toLowerCase().includes(term));
  }, [menu, category, q]);

  // Read from the live list, so an edit or a new photo shows up immediately.
  const selected = selectedId ? menu.find((m) => m.id === selectedId) ?? null : null;

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      {/* The whole point of this screen: one catalogue, every filial. */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          gap: 9,
          padding: '10px 14px',
          borderRadius: 'var(--radius-md)',
          background: 'var(--color-accent-100)',
          color: 'var(--color-accent-400)',
          fontSize: 13,
        }}
      >
        <Storefront weight="fill" style={{ flexShrink: 0 }} />
        <span>
          This menu is served at{' '}
          <strong>
            all {branches.length} branch{branches.length === 1 ? '' : 'es'}
          </strong>{' '}
          — every change here applies everywhere at once.
        </span>
      </div>

      <div style={{ display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap' }}>
        <input className="input" value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search menu or origin" style={{ width: 'auto', flex: '1 1 180px', minWidth: 0 }} />
        <select className="input" value={category} onChange={(e) => setCategory(e.target.value)} style={{ width: 'auto' }}>
          <option value="">All categories</option>
          {MENU_CATEGORIES.map((c) => (
            <option key={c} value={c}>
              {c}
            </option>
          ))}
        </select>
        <button className="btn btn-primary" onClick={() => setCreating(true)} style={{ gap: 6 }}>
          <Plus /> New item
        </button>
      </div>

      {loading && menu.length === 0 && (
        <div className="text-muted" style={{ padding: '40px 0', textAlign: 'center' }}>
          Loading…
        </div>
      )}

      {!loading && rows.length === 0 && (
        <div style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', padding: 32, boxShadow: 'var(--shadow-sm)', textAlign: 'center' }}>
          <h3 style={{ fontSize: 18, margin: '0 0 6px' }}>{menu.length === 0 ? 'The menu is empty' : 'Nothing matches'}</h3>
          <p className="text-muted" style={{ fontSize: 14, margin: 0 }}>
            {menu.length === 0 ? 'Add the first item and it appears at every branch.' : 'Try a different search or category.'}
          </p>
        </div>
      )}

      <div className="ow-menu-layout">
        {/* Cards rather than a table, so this reads the same on a phone. */}
        <div className="ow-menu-grid">
          {rows.map((item) => {
            const count = item.ingredients?.length ?? 0;
            return (
              <article
                key={item.id}
                onClick={() => setSelectedId(item.id)}
                className={`ow-menu-card${item.id === selectedId ? ' is-selected' : ''}`}
              >
                <div
                  style={{
                    height: 116,
                    borderRadius: 'var(--radius-sm)',
                    background: 'var(--color-neutral-900)',
                    display: 'grid',
                    placeItems: 'center',
                    overflow: 'hidden',
                  }}
                >
                  {item.imageUrl ? (
                    <img src={item.imageUrl} alt={item.name} loading="lazy" style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
                  ) : (
                    <ImageIcon style={{ fontSize: 22, opacity: 0.4 }} />
                  )}
                </div>

                <div style={{ display: 'flex', alignItems: 'flex-start', gap: 10 }}>
                  <div style={{ minWidth: 0 }}>
                    <h3 style={{ fontSize: 16, margin: '0 0 2px' }}>{item.name}</h3>
                    <span className="tag tag-neutral">{item.category}</span>
                  </div>
                  <div style={{ marginLeft: 'auto', fontFamily: 'var(--font-heading)', fontSize: 18, flexShrink: 0 }}>{usd(item.price)}</div>
                </div>

                {item.description && (
                  <p className="text-muted" style={{ fontSize: 13, margin: 0 }}>
                    {item.description}
                  </p>
                )}

                <div className="text-muted" style={{ display: 'flex', gap: 12, flexWrap: 'wrap', fontSize: 12 }}>
                  <Chip icon={<Coffee />} value={item.roast || null} />
                  <Chip icon={<Fire />} value={typeof item.caffeineMg === 'number' ? `${item.caffeineMg} mg` : null} />
                  <Chip icon={<Drop />} value={typeof item.calories === 'number' ? `${item.calories} kcal` : null} />
                  <Chip icon={<Clock />} value={typeof item.prepMinutes === 'number' ? `${item.prepMinutes} min` : null} />
                  <Chip icon={<ListDashes />} value={count > 0 ? `${count} ingredient${count === 1 ? '' : 's'}` : null} />
                </div>

                <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginTop: 'auto' }}>
                  <span className={`tag ${item.available ? 'tag-teal' : 'tag-danger'}`}>{item.available ? 'Available' : 'Unavailable'}</span>
                  <span className="text-muted" style={{ marginLeft: 'auto', fontSize: 12 }}>
                    View details →
                  </span>
                </div>
              </article>
            );
          })}
        </div>

        {selected && (
          <OwnerMenuDetail
            key={selected.id}
            item={selected}
            onClose={() => setSelectedId(null)}
            onEdit={(it) => setEditing(it)}
          />
        )}
      </div>

      {(creating || editing) && <OwnerMenuDialog item={editing} onClose={() => { setCreating(false); setEditing(null); }} />}
    </div>
  );
}
