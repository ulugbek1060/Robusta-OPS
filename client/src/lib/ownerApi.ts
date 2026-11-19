import { request, requestForm, type PageParams } from './http';
import { qs, type Page } from './paged';
import type { Banner, BannerFields, BannerLang, BannerList } from '../types/banner';
import type { Branch, BranchImageKind } from '../types/branch';
import type { BranchMenuPatch, BranchMenuRow, ItemAtBranch, TopSeller } from '../types/branchMenu';
import type { Ingredient, MenuItem, MenuSize, SizeId } from '../types/menuItem';
import type { Worker, WorkerRole } from '../types/worker';
import type { OwnerSession } from '../types/session';
import type { Product, ProductPayload, ReportQuery, ShopStats } from '../types/product';
import type { AppUser, AppUserDetail, AppUserPatch } from '../types/appUser';
import type { LoyaltyRules, LoyaltySettings, PointsMismatch, PointsMove, PointsQuery } from '../types/loyalty';

export interface OwnerOverviewRow {
  branch: Branch;
  revenue30d: number;
  orders30d: number;
  openTickets: number;
  workers: number;
  menuItems: number;
  customers: number;
}

export interface OwnerOverview {
  days: number;
  branches: OwnerOverviewRow[];
  totals: { branches: number; revenue30d: number; orders30d: number; openTickets: number; workers: number };
}

export interface WorkerPayload {
  name: string;
  phone: string;
  password?: string;
  role: WorkerRole;
  branchId: string;
  active?: boolean;
}

/** What the owner's menu form sends. `null` clears an optional count. */
export interface MenuPayload {
  name: string;
  category: MenuItem['category'];
  price: number;
  /** S/M/L, on or off. With any on, the server sets `price` from the default size. */
  sizes: MenuSize[];
  description: string;
  roast: MenuItem['roast'];
  origin: string;
  caffeineMg: number | null;
  calories: number | null;
  prepMinutes: number | null;
  ingredients: Ingredient[];
  available: boolean;
  /** Owner only: a branch's id to sell it only there, or null for every branch. */
  branchId?: string | null;
}

/**
 * The owner app's API — its own sign-in, plus branch, staff and menu
 * management. The staff bundle never imports this module.
 */
export const ownerApi = {
  login: (phone: string, password: string) =>
    request<OwnerSession>('/owner-auth/login', { method: 'POST', body: JSON.stringify({ phone, password }) }),
  logout: () => request<{ ok: true }>('/owner-auth/logout', { method: 'POST' }),
  me: () => request<OwnerSession>('/owner-auth/me'),

  overview: () => request<OwnerOverview>('/owner/overview'),

  listBranches: (params: PageParams & { scope?: string } = {}) => request<Page<Branch>>(`/owner/branches${qs({ ...params })}`),
  allBranches: () => request<Page<Branch>>('/owner/branches?all=true').then((p) => p.docs),
  createBranch: (patch: Partial<Branch>) => request<Branch>('/owner/branches', { method: 'POST', body: JSON.stringify(patch) }),
  updateBranch: (id: string, patch: Partial<Branch>) => request<Branch>(`/owner/branches/${id}`, { method: 'PATCH', body: JSON.stringify(patch) }),
  archiveBranch: (id: string) => request<Branch>(`/owner/branches/${id}`, { method: 'DELETE' }),
  /** Replaces the branch's logo or background photo; the server deletes the old file. */
  uploadBranchImage: (id: string, kind: BranchImageKind, file: File) => {
    const body = new FormData();
    body.append('image', file);
    return requestForm<Branch>(`/owner/branches/${id}/${kind}`, body);
  },
  removeBranchImage: (id: string, kind: BranchImageKind) => request<Branch>(`/owner/branches/${id}/${kind}`, { method: 'DELETE' }),

  /* — a branch's own menu and prices — */
  branchMenu: (id: string, params: PageParams & { category?: string; changed?: boolean } = {}) =>
    request<Page<BranchMenuRow>>(`/owner/branches/${id}/menu${qs({ ...params, changed: params.changed ? 'true' : undefined })}`),
  updateBranchMenuItem: (id: string, itemId: string, patch: BranchMenuPatch) =>
    request<BranchMenuRow>(`/owner/branches/${id}/menu/${itemId}`, { method: 'PATCH', body: JSON.stringify(patch) }),
  resetBranchMenuItem: (id: string, itemId: string) => request<BranchMenuRow>(`/owner/branches/${id}/menu/${itemId}`, { method: 'DELETE' }),
  copyBranchMenu: (id: string, fromId: string) =>
    request<{ ok: true; copied: number }>(`/owner/branches/${id}/menu/copy-from/${fromId}`, { method: 'POST' }),
  /** Best sellers of the last 30 days, chain-wide or at one branch; topped up with the system's picks. */
  topSellers: (params: { branchId?: string; limit?: number } = {}) =>
    request<{ docs: TopSeller[] }>(`/owner/top-sellers${qs({ ...params })}`).then((r) => r.docs),
  itemAtBranches: (itemId: string) => request<{ docs: ItemAtBranch[] }>(`/owner/menu/${itemId}/branches`).then((r) => r.docs),

  listWorkers: (params: PageParams & { branchId?: string } = {}) => request<Page<Worker>>(`/owner/workers${qs({ ...params })}`),
  allWorkers: () => request<Page<Worker>>('/owner/workers?all=true').then((p) => p.docs),
  createWorker: (payload: WorkerPayload) => request<Worker>('/owner/workers', { method: 'POST', body: JSON.stringify(payload) }),
  updateWorker: (id: string, patch: Partial<WorkerPayload>) => request<Worker>(`/owner/workers/${id}`, { method: 'PATCH', body: JSON.stringify(patch) }),
  deleteWorker: (id: string) => request<{ ok: true }>(`/owner/workers/${id}`, { method: 'DELETE' }),

  /* — the chain-wide menu — */
  listMenu: (params: PageParams & { scope?: string; category?: string } = {}) => request<Page<MenuItem>>(`/owner/menu${qs({ ...params })}`),
  allMenu: () => request<Page<MenuItem>>('/owner/menu?all=true&scope=all').then((p) => p.docs),
  getMenuItem: (id: string) => request<MenuItem>(`/owner/menu/${id}`),
  createMenuItem: (payload: MenuPayload) => request<MenuItem>('/owner/menu', { method: 'POST', body: JSON.stringify(payload) }),
  updateMenuItem: (id: string, patch: Partial<MenuPayload> & { archived?: boolean }) =>
    request<MenuItem>(`/owner/menu/${id}`, { method: 'PATCH', body: JSON.stringify(patch) }),
  deleteMenuItem: (id: string) => request<{ ok: true }>(`/owner/menu/${id}`, { method: 'DELETE' }),
  /** Switches one size (S/M/L) of an item on or off. */
  setSizeEnabled: (id: string, sizeId: SizeId, enabled: boolean) =>
    request<MenuItem>(`/owner/menu/${id}/sizes/${sizeId}`, { method: 'PATCH', body: JSON.stringify({ enabled }) }),

  /** Replaces the item's photo. The server deletes whatever it had before. */
  uploadMenuImage: (id: string, file: File) => {
    const body = new FormData();
    body.append('image', file);
    return requestForm<MenuItem>(`/owner/menu/${id}/image`, body);
  },
  removeMenuImage: (id: string) => request<MenuItem>(`/owner/menu/${id}/image`, { method: 'DELETE' }),

  /* — the shop (docs/products.md) — */
  allProducts: (scope = 'live') => request<Page<Product>>(`/owner/products?all=true&scope=${scope}`).then((p) => p.docs),
  createProduct: (payload: ProductPayload) => request<Product>('/owner/products', { method: 'POST', body: JSON.stringify(payload) }),
  updateProduct: (id: string, patch: Partial<ProductPayload> & { imageUrls?: string[]; archived?: boolean }) =>
    request<Product>(`/owner/products/${id}`, { method: 'PATCH', body: JSON.stringify(patch) }),
  archiveProduct: (id: string) => request<{ ok: true }>(`/owner/products/${id}`, { method: 'DELETE' }),
  /** Back from the archive, as it was before (on sale or hidden). */
  restoreProduct: (id: string) => request<Product>(`/owner/products/${id}/restore`, { method: 'POST' }),
  addProductImage: (id: string, file: File) => {
    const body = new FormData();
    body.append('image', file);
    return requestForm<Product>(`/owner/products/${id}/images`, body);
  },
  removeProductImage: (id: string, url: string) => request<Product>(`/owner/products/${id}/images${qs({ url })}`, { method: 'DELETE' }),
  /** Shop statistics by date (docs/shop-cost-and-reports.md). */
  shopStats: (q: ReportQuery = {}) => request<ShopStats>(`/owner/shop/stats${qs({ ...q })}`),

  /* — loyalty points (docs/loyalty-points.md) — */
  loyaltySettings: () => request<LoyaltySettings>('/owner/loyalty/settings'),
  saveLoyaltySettings: (rules: Partial<LoyaltyRules>) =>
    request<LoyaltySettings>('/owner/loyalty/settings', { method: 'PUT', body: JSON.stringify(rules) }),
  pointsMoves: (q: PointsQuery = {}) => request<Page<PointsMove>>(`/owner/loyalty/moves${qs({ ...q })}`),

  appUsers: (params: PageParams & { status?: 'frozen' | 'active' } = {}) => request<Page<AppUser>>(`/owner/app-users${qs({ ...params })}`),
  appUser: (id: string) => request<AppUserDetail>(`/owner/app-users/${id}`),
  updateAppUser: (id: string, patch: AppUserPatch) => request<AppUserDetail>(`/owner/app-users/${id}`, { method: 'PATCH', body: JSON.stringify(patch) }),
  freezeAppUser: (id: string, reason: string) => request<AppUserDetail>(`/owner/app-users/${id}/freeze`, { method: 'POST', body: JSON.stringify({ reason }) }),
  unfreezeAppUser: (id: string) => request<AppUserDetail>(`/owner/app-users/${id}/unfreeze`, { method: 'POST' }),
  pointsMovesCsvUrl: (q: Omit<PointsQuery, 'page' | 'limit'> = {}) => `/api/owner/loyalty/moves${qs({ ...q, format: 'csv' })}`,
  /* — home-screen banners in the customer app (docs/banners.md) — */
  banners: () => request<BannerList>('/owner/banners'),
  /** The picture and the fields in one request, so a banner never exists without its picture. */
  createBanner: (image: File, fields: BannerFields) => {
    const body = new FormData();
    body.append('image', image);
    for (const [k, v] of Object.entries(fields)) {
      if (v === undefined) continue;
      body.append(k, Array.isArray(v) ? JSON.stringify(v) : v === null ? '' : String(v));
    }
    return requestForm<Banner>('/owner/banners', body);
  },
  updateBanner: (id: string, fields: BannerFields) => request<Banner>(`/owner/banners/${id}`, { method: 'PATCH', body: JSON.stringify(fields) }),
  /** The main picture, or one language's when `lang` is given. */
  setBannerImage: (id: string, file: File, lang?: BannerLang) => {
    const body = new FormData();
    body.append('image', file);
    return requestForm<Banner>(`/owner/banners/${id}/image${lang ? `/${lang}` : ''}`, body, 'PUT');
  },
  removeBannerImage: (id: string, lang: BannerLang) => request<Banner>(`/owner/banners/${id}/image/${lang}`, { method: 'DELETE' }),
  /** Every banner's id exactly once; a stale list gets 409 BANNERS_CHANGED. */
  reorderBanners: (ids: string[]) => request<BannerList>('/owner/banners/order', { method: 'PUT', body: JSON.stringify({ ids }) }),
  deleteBanner: (id: string) => request<{ ok: true }>(`/owner/banners/${id}`, { method: 'DELETE' }),

  pointsMismatches: () => request<{ docs: PointsMismatch[] }>('/owner/loyalty/mismatches'),
};
