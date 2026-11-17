import { useMemo } from 'react';
import MenuCatalog from '../../components/menu/MenuCatalog';
import { MenuOpsProvider, type MenuOps } from '../../components/menu/MenuOps';
import type { MenuPayload } from '../../lib/ownerApi';
import { useOwner } from './OwnerContext';

/** The owner's menu: the shared menu page over the chain-wide API. */
export default function OwnerMenu() {
  const owner = useOwner();
  const ops = useMemo<MenuOps>(
    () => ({
      scope: 'owner',
      menu: owner.menu,
      loading: owner.loading,
      branchCount: owner.branches.filter((b) => !b.archived).length,
      branches: owner.branches.filter((b) => !b.archived).map((b) => ({ id: b.id, name: b.name })),
      // The owner context reloads everything after each of these.
      createMenuItem: (p) => owner.createMenuItem(p as MenuPayload),
      updateMenuItem: (id, p) => owner.updateMenuItem(id, p as Partial<MenuPayload>),
      deleteMenuItem: owner.deleteMenuItem,
      setSizeEnabled: owner.setSizeEnabled,
      uploadMenuImage: owner.uploadMenuImage,
      removeMenuImage: owner.removeMenuImage,
    }),
    [owner]
  );
  return (
    <MenuOpsProvider value={ops}>
      <MenuCatalog />
    </MenuOpsProvider>
  );
}
