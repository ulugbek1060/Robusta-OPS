import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { ownerApi, type MenuPayload, type OwnerOverview, type WorkerPayload } from '../../lib/ownerApi';
import type { Branch, BranchImageKind } from '../../types/branch';
import type { MenuItem, SizeId } from '../../types/menuItem';
import type { Worker } from '../../types/worker';
import { useT } from '../../i18n/I18nContext';

interface OwnerContextValue {
  branches: Branch[];
  workers: Worker[];
  menu: MenuItem[];
  overview: OwnerOverview | null;
  loading: boolean;

  refreshAll: () => Promise<void>;

  /** Returns the saved branch, so a new one's id is available for its images. */
  createBranch: (patch: Partial<Branch>) => Promise<Branch>;
  updateBranch: (id: string, patch: Partial<Branch>) => Promise<Branch>;
  archiveBranch: (id: string) => Promise<unknown>;
  uploadBranchImage: (id: string, kind: BranchImageKind, file: File) => Promise<Branch>;
  removeBranchImage: (id: string, kind: BranchImageKind) => Promise<Branch>;

  createWorker: (payload: WorkerPayload) => Promise<unknown>;
  updateWorker: (id: string, patch: Partial<WorkerPayload>) => Promise<unknown>;
  deleteWorker: (id: string) => Promise<unknown>;

  /** Returns the saved item, so a new one's id is available for the photo. */
  createMenuItem: (payload: MenuPayload) => Promise<MenuItem>;
  updateMenuItem: (id: string, patch: Partial<MenuPayload> & { archived?: boolean }) => Promise<MenuItem>;
  deleteMenuItem: (id: string) => Promise<unknown>;
  setSizeEnabled: (id: string, sizeId: SizeId, enabled: boolean) => Promise<MenuItem>;
  uploadMenuImage: (id: string, file: File) => Promise<MenuItem>;
  removeMenuImage: (id: string) => Promise<MenuItem>;

  /** Branch id → name, for the worker table. */
  branchName: (id: string) => string;
}

const OwnerContext = createContext<OwnerContextValue | null>(null);

export function OwnerProvider({ children }: { children: ReactNode }) {
  const { t } = useT();
  const [branches, setBranches] = useState<Branch[]>([]);
  const [workers, setWorkers] = useState<Worker[]>([]);
  const [menu, setMenu] = useState<MenuItem[]>([]);
  const [overview, setOverview] = useState<OwnerOverview | null>(null);
  const [loading, setLoading] = useState(true);

  // The owner's lists are small — a handful of branches, their staff and one
  // menu — so they are fetched whole rather than paged.
  const refreshAll = useCallback(async () => {
    const [b, w, m, o] = await Promise.all([ownerApi.allBranches(), ownerApi.allWorkers(), ownerApi.allMenu(), ownerApi.overview()]);
    setBranches(b);
    setWorkers(w);
    setMenu(m);
    setOverview(o);
  }, []);

  useEffect(() => {
    refreshAll().finally(() => setLoading(false));
  }, [refreshAll]);

  // Every mutation changes the overview counts too, so they all reload together.
  const mutations = useMemo(() => {
    const thenRefresh =
      <A extends unknown[], R>(call: (...args: A) => Promise<R>) =>
      async (...args: A): Promise<R> => {
        const result = await call(...args);
        await refreshAll();
        return result;
      };
    return {
      createBranch: thenRefresh(ownerApi.createBranch),
      updateBranch: thenRefresh(ownerApi.updateBranch),
      archiveBranch: thenRefresh(ownerApi.archiveBranch),
      uploadBranchImage: thenRefresh(ownerApi.uploadBranchImage),
      removeBranchImage: thenRefresh(ownerApi.removeBranchImage),
      createWorker: thenRefresh(ownerApi.createWorker),
      updateWorker: thenRefresh(ownerApi.updateWorker),
      deleteWorker: thenRefresh(ownerApi.deleteWorker),
      createMenuItem: thenRefresh(ownerApi.createMenuItem),
      updateMenuItem: thenRefresh(ownerApi.updateMenuItem),
      deleteMenuItem: thenRefresh(ownerApi.deleteMenuItem),
      setSizeEnabled: thenRefresh(ownerApi.setSizeEnabled),
      uploadMenuImage: thenRefresh(ownerApi.uploadMenuImage),
      removeMenuImage: thenRefresh(ownerApi.removeMenuImage),
    };
  }, [refreshAll]);

  const branchName = useCallback(
    (id: string) => branches.find((b) => b.id === id)?.name ?? t('workers.unassigned'),
    [branches, t]
  );

  return (
    <OwnerContext.Provider
      value={{
        branches,
        workers,
        menu,
        overview,
        loading,
        refreshAll,
        ...mutations,
        branchName,
      }}
    >
      {children}
    </OwnerContext.Provider>
  );
}

export function useOwner(): OwnerContextValue {
  const ctx = useContext(OwnerContext);
  if (!ctx) throw new Error('useOwner must be used within OwnerProvider');
  return ctx;
}
