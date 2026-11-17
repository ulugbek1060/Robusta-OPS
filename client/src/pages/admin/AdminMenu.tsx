import { useMemo } from 'react';
import MenuCatalog from '../../components/menu/MenuCatalog';
import { MenuOpsProvider, type MenuOps } from '../../components/menu/MenuOps';
import { api } from '../../lib/api';
import { useAdmin } from './AdminContext';

/**
 * A branch's menu: the very same page as the owner's — cards, detail, the full
 * editor with photo, ingredients and coffee detail, and Active / Inactive —
 * over the branch API. Prices shown are this branch's.
 */
export default function AdminMenu() {
  const { menu, loadingMenu, refreshMenu } = useAdmin();
  const ops = useMemo<MenuOps>(
    () => ({
      scope: 'branch',
      menu,
      loading: loadingMenu,
      branchCount: 1,
      createMenuItem: api.createMenuItem,
      updateMenuItem: api.updateMenuItem,
      deleteMenuItem: api.deleteMenuItem,
      setSizeEnabled: api.setSizeEnabled,
      uploadMenuImage: api.uploadMenuImage,
      removeMenuImage: api.removeMenuImage,
      afterSave: refreshMenu,
    }),
    [menu, loadingMenu, refreshMenu]
  );
  return (
    <MenuOpsProvider value={ops}>
      <MenuCatalog />
    </MenuOpsProvider>
  );
}
