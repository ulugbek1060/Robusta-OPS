import type { MenuItem } from '../../types/menuItem';
import MenuItemEditorDialog from '../../components/MenuItemEditorDialog';
import { useOwner } from './OwnerContext';

/** The owner's editor for a chain menu item; the owner context refreshes after each call. */
export default function OwnerMenuDialog({ item, onClose }: { item: MenuItem | null; onClose: () => void }) {
  const { createMenuItem, updateMenuItem, uploadMenuImage, removeMenuImage } = useOwner();
  return (
    <MenuItemEditorDialog
      item={item}
      onClose={onClose}
      ops={{
        createMenuItem: (p) => createMenuItem(p as Parameters<typeof createMenuItem>[0]),
        updateMenuItem: (id, p) => updateMenuItem(id, p as Parameters<typeof updateMenuItem>[1]),
        uploadMenuImage,
        removeMenuImage,
      }}
    />
  );
}
