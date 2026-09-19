import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from 'react';
import { ownerApi, type MenuPayload, type OwnerOverview, type WorkerPayload } from '../../lib/ownerApi';
import type { Branch } from '../../types/branch';
import type { MenuItem } from '../../types/menuItem';
import type { Worker } from '../../types/worker';

interface OwnerContextValue {
  branches: Branch[];
  workers: Worker[];
  menu: MenuItem[];
  overview: OwnerOverview | null;
  loading: boolean;

  refreshAll: () => Promise<void>;

  createBranch: (patch: Partial<Branch>) => Promise<void>;
  updateBranch: (id: string, patch: Partial<Branch>) => Promise<void>;
  archiveBranch: (id: string) => Promise<void>;

  createWorker: (payload: WorkerPayload) => Promise<void>;
  updateWorker: (id: string, patch: Partial<WorkerPayload>) => Promise<void>;
  deleteWorker: (id: string) => Promise<void>;

  /** Returns the saved item, so a new one's id is available for the photo. */
  createMenuItem: (payload: MenuPayload) => Promise<MenuItem>;
  updateMenuItem: (id: string, patch: Partial<MenuPayload> & { archived?: boolean }) => Promise<MenuItem>;
  deleteMenuItem: (id: string) => Promise<void>;
  uploadMenuImage: (id: string, file: File) => Promise<MenuItem>;
  removeMenuImage: (id: string) => Promise<MenuItem>;

  /** Branch id → name, for the worker table. */
  branchName: (id: string) => string;
}

const OwnerContext = createContext<OwnerContextValue | null>(null);

export function OwnerProvider({ children }: { children: ReactNode }) {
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
  const createBranch = useCallback(async (patch: Partial<Branch>) => {
    await ownerApi.createBranch(patch);
    await refreshAll();
  }, [refreshAll]);

  const updateBranch = useCallback(async (id: string, patch: Partial<Branch>) => {
    await ownerApi.updateBranch(id, patch);
    await refreshAll();
  }, [refreshAll]);

  const archiveBranch = useCallback(async (id: string) => {
    await ownerApi.archiveBranch(id);
    await refreshAll();
  }, [refreshAll]);

  const createWorker = useCallback(async (payload: WorkerPayload) => {
    await ownerApi.createWorker(payload);
    await refreshAll();
  }, [refreshAll]);

  const updateWorker = useCallback(async (id: string, patch: Partial<WorkerPayload>) => {
    await ownerApi.updateWorker(id, patch);
    await refreshAll();
  }, [refreshAll]);

  const deleteWorker = useCallback(async (id: string) => {
    await ownerApi.deleteWorker(id);
    await refreshAll();
  }, [refreshAll]);

  const createMenuItem = useCallback(async (payload: MenuPayload) => {
    const item = await ownerApi.createMenuItem(payload);
    await refreshAll();
    return item;
  }, [refreshAll]);

  const updateMenuItem = useCallback(async (id: string, patch: Partial<MenuPayload> & { archived?: boolean }) => {
    const item = await ownerApi.updateMenuItem(id, patch);
    await refreshAll();
    return item;
  }, [refreshAll]);

  const deleteMenuItem = useCallback(async (id: string) => {
    await ownerApi.deleteMenuItem(id);
    await refreshAll();
  }, [refreshAll]);

  const uploadMenuImage = useCallback(async (id: string, file: File) => {
    const item = await ownerApi.uploadMenuImage(id, file);
    await refreshAll();
    return item;
  }, [refreshAll]);

  const removeMenuImage = useCallback(async (id: string) => {
    const item = await ownerApi.removeMenuImage(id);
    await refreshAll();
    return item;
  }, [refreshAll]);

  const branchName = useCallback(
    (id: string) => branches.find((b) => b.id === id)?.name ?? 'Unassigned',
    [branches]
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
        createBranch,
        updateBranch,
        archiveBranch,
        createWorker,
        updateWorker,
        deleteWorker,
        createMenuItem,
        updateMenuItem,
        deleteMenuItem,
        uploadMenuImage,
        removeMenuImage,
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
