import { createContext, useContext, type ReactNode } from 'react';
import type { MenuItem, SizeId } from '../../types/menuItem';

/**
 * Everything the menu screens need, so the owner panel and the branch panel
 * show the very same menu page, detail panel and editor — each passes its
 * own API calls. See docs/menu-active-and-branches.md.
 */
export interface MenuOps {
  /** 'owner': the chain menu with per-branch prices; 'branch': one branch's view of it. */
  scope: 'owner' | 'branch';
  menu: MenuItem[];
  loading: boolean;
  /** How many branches serve the menu (owner banner). */
  branchCount: number;
  /** Owner: the live branches, to name a branch item's branch and pick one in the editor. */
  branches?: { id: string; name: string }[];
  createMenuItem: (payload: Partial<MenuItem>) => Promise<MenuItem>;
  updateMenuItem: (id: string, patch: Partial<MenuItem>) => Promise<MenuItem>;
  deleteMenuItem: (id: string) => Promise<unknown>;
  setSizeEnabled: (id: string, sizeId: SizeId, enabled: boolean) => Promise<MenuItem>;
  uploadMenuImage: (id: string, file: File) => Promise<MenuItem>;
  removeMenuImage: (id: string) => Promise<MenuItem>;
  /** Reloads the list after a change, when the calls above don't already. */
  afterSave?: () => Promise<unknown> | void;
}

const MenuOpsContext = createContext<MenuOps | null>(null);

export function MenuOpsProvider({ value, children }: { value: MenuOps; children: ReactNode }) {
  return <MenuOpsContext.Provider value={value}>{children}</MenuOpsContext.Provider>;
}

export function useMenuOps(): MenuOps {
  const ops = useContext(MenuOpsContext);
  if (!ops) throw new Error('useMenuOps must be used inside <MenuOpsProvider>');
  return ops;
}
