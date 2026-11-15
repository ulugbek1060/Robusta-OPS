import { useState } from 'react';
import { PencilSimple, Plus, TrashSimple } from '@phosphor-icons/react';
import { useAdmin } from './AdminContext';
import { useUi } from '../../state/UiContext';
import { api } from '../../lib/api';
import { listedHere, soldHere, type MenuItem, type SizeId } from '../../types/menuItem';
import { SizeToggles, priceText } from '../../components/SizeEditor';
import { errorMessage } from '../../lib/http';
import MenuItemFormDialog from './MenuItemFormDialog';
import { useT } from '../../i18n/I18nContext';

export default function AdminMenu() {
  const { menu, refreshMenu, q, setQ } = useAdmin();
  const { flash } = useUi();
  const { t } = useT();
  const [dialogItem, setDialogItem] = useState<MenuItem | null | 'new'>(null);

  const query = q.toLowerCase().trim();
  const rows = menu.filter((m) => !m.archived && (!query || `${m.name} ${m.category}`.toLowerCase().includes(query)));

  const toggleAvailable = async (item: MenuItem) => {
    await api.updateMenuItem(item.id, { available: !item.available });
    await refreshMenu();
  };

  const toggleSize = async (item: MenuItem, sizeId: SizeId, enabled: boolean) => {
    try {
      await api.setSizeEnabled(item.id, sizeId, enabled);
      await refreshMenu();
    } catch (err) {
      flash(errorMessage(err, t('common.somethingWrong')));
    }
  };

  const remove = async (item: MenuItem) => {
    await api.deleteMenuItem(item.id);
    await refreshMenu();
    flash(t('menu.removed', { name: item.name }));
  };

  return (
    <div>
      <div style={{ display: 'flex', gap: 9, flexWrap: 'wrap', alignItems: 'center', marginBottom: 16 }}>
        <input className="input" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('menu.search')} style={{ width: 'auto', minWidth: 240 }} />
        <button className="btn btn-primary" style={{ marginLeft: 'auto', gap: 7 }} onClick={() => setDialogItem('new')}>
          <Plus />
          {t('common.newItem')}
        </button>
      </div>

      <div className="ad-scroll" style={{ background: 'var(--color-surface)', borderRadius: 'var(--radius-md)', boxShadow: 'var(--shadow-sm)', padding: '4px 16px 12px' }}>
        <table className="table" style={{ minWidth: 780 }}>
          <thead>
            <tr>
              <th>{t('col.item')}</th>
              <th>{t('col.category')}</th>
              <th>{t('col.price')}</th>
              <th>{t('sizes.title')}</th>
              <th>{t('col.available')}</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            {rows.map((item) => (
              <tr key={item.id}>
                <td>
                  <div style={{ fontSize: 14 }}>{item.name}</div>
                  <div className="text-muted" style={{ fontSize: 12, maxWidth: 320 }}>
                    {item.description}
                  </div>
                </td>
                <td>
                  <span className="tag tag-neutral">{t(`category.${item.category}`)}</span>
                </td>
                <td style={{ fontSize: 14 }}>
                  {/* What this branch charges; the chain price beside it when the owner set another here. */}
                  {listedHere(item) ? priceText(soldHere(item)) : <span className="tag tag-neutral">{t('branchMenu.notSoldHere')}</span>}
                  {item.atBranch?.overridden && listedHere(item) && (
                    <div className="text-muted" style={{ fontSize: 11 }} title={t('adminMenu.ownPriceHint')}>
                      {t('adminMenu.chainPrice', { price: priceText(item) })}
                    </div>
                  )}
                </td>
                <td>
                  <SizeToggles item={item} onToggle={(sizeId, on) => void toggleSize(item, sizeId, on)} />
                </td>
                <td>
                  <button className={`tag ${item.available ? 'tag-teal' : 'tag-danger'}`} style={{ cursor: 'pointer', border: 0 }} onClick={() => toggleAvailable(item)}>
                    {item.available ? t('common.available') : t('common.unavailable')}
                  </button>
                </td>
                <td>
                  <div style={{ display: 'flex', gap: 4, justifyContent: 'flex-end' }}>
                    <button className="btn btn-ghost btn-icon" onClick={() => setDialogItem(item)} title={t('common.edit')}>
                      <PencilSimple />
                    </button>
                    <button className="btn btn-ghost btn-icon" onClick={() => remove(item)} title={t('common.remove')}>
                      <TrashSimple />
                    </button>
                  </div>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        {rows.length === 0 && (
          <div className="text-muted" style={{ padding: 40, textAlign: 'center', fontSize: 14 }}>
            {t('menu.empty')}
          </div>
        )}
      </div>

      {dialogItem !== null && <MenuItemFormDialog item={dialogItem === 'new' ? null : dialogItem} onClose={() => setDialogItem(null)} />}
    </div>
  );
}
