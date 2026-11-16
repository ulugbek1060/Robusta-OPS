import type { MenuItem } from '../../types/menuItem';
import MenuItemEditorDialog from '../../components/MenuItemEditorDialog';
import { useAdmin } from './AdminContext';
import { api } from '../../lib/api';

/**
 * The branch panel's editor: the same full form as the owner's — photo,
 * sizes, ingredients and coffee detail — saved through the branch API.
 */
export default function MenuItemFormDialog({ item, onClose }: { item: MenuItem | null; onClose: () => void }) {
  const { refreshMenu } = useAdmin();
  return (
    <MenuItemEditorDialog
      item={item}
      onClose={onClose}
      ops={{
        createMenuItem: api.createMenuItem,
        updateMenuItem: api.updateMenuItem,
        uploadMenuImage: api.uploadMenuImage,
        removeMenuImage: api.removeMenuImage,
        afterSave: refreshMenu,
      }}
    />
  );
}
