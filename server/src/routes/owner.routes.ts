import { Router } from 'express';
import { requireOwner } from '../middleware/session.js';
import { wrap } from '../lib/asyncRoute.js';
import { getStats, getTurnover } from '../controllers/shopReports.controller.js';
import { uploadImage } from '../lib/upload.js';
import {
  createBanner,
  deleteBanner,
  deleteBannerLangImage,
  listBanners,
  reorderBanners,
  setBannerImage,
  updateBanner,
} from '../controllers/banners.controller.js';
import { freezeAppUser, getAppUser, listAppUsers, unfreezeAppUser, updateAppUser } from '../controllers/appUsers.controller.js';
import { getLoyaltySettings, listPointsMismatches, listPointsMoves, updateLoyaltySettings } from '../controllers/loyalty.controller.js';
import {
  archiveBranch,
  createBranch,
  createWorker,
  deleteWorker,
  listBranches,
  listWorkers,
  ownerOverview,
  updateBranch,
  updateWorker,
} from '../controllers/owner.controller.js';
import {
  copyBranchMenu,
  deleteBranchImage,
  itemAtBranches,
  listBranchMenu,
  listTopSellers,
  resetBranchMenuItem,
  setBranchImage,
  updateBranchMenuItem,
} from '../controllers/branchMenu.controller.js';
import {
  createMenuItem,
  deleteMenuImage,
  deleteMenuItem,
  getMenuItem,
  listMenu,
  setMenuImage,
  setSizeEnabled,
  updateMenuItem,
} from '../controllers/menu.controller.js';
import {
  addProductImage,
  archiveProduct,
  createProduct,
  deleteProductImage,
  getProduct,
  listProducts,
  listStockMoves,
  productStock,
  restoreProduct,
  stockMatrix,
  updateBranchStock,
  updateProduct,
} from '../controllers/products.controller.js';

/** Everything here is owner-only — the guard is applied to the whole router. */
export const ownerRouter = Router();

ownerRouter.use(requireOwner);

ownerRouter.get('/overview', wrap(ownerOverview));

// Home-screen banners in the customer app (docs/banners.md). `order` before `:id`.
ownerRouter.get('/banners', wrap(listBanners));
ownerRouter.post('/banners', uploadImage, wrap(createBanner));
ownerRouter.put('/banners/order', wrap(reorderBanners));
ownerRouter.patch('/banners/:id', wrap(updateBanner));
ownerRouter.put('/banners/:id/image', uploadImage, wrap(setBannerImage));
ownerRouter.put('/banners/:id/image/:lang', uploadImage, wrap(setBannerImage));
ownerRouter.delete('/banners/:id/image/:lang', wrap(deleteBannerLangImage));
ownerRouter.delete('/banners/:id', wrap(deleteBanner));
ownerRouter.get('/top-sellers', wrap(listTopSellers));

ownerRouter.get('/branches', wrap(listBranches));
ownerRouter.post('/branches', wrap(createBranch));
ownerRouter.patch('/branches/:id', wrap(updateBranch));
ownerRouter.delete('/branches/:id', wrap(archiveBranch));

// The branch's face: logo and background photo (field `image`), bio via PATCH above.
ownerRouter.post('/branches/:id/logo', uploadImage, wrap(setBranchImage('logo')));
ownerRouter.delete('/branches/:id/logo', wrap(deleteBranchImage('logo')));
ownerRouter.post('/branches/:id/cover', uploadImage, wrap(setBranchImage('cover')));
ownerRouter.delete('/branches/:id/cover', wrap(deleteBranchImage('cover')));

// What the branch sells and at what price, on top of the chain menu.
ownerRouter.get('/branches/:id/menu', wrap(listBranchMenu));
ownerRouter.patch('/branches/:id/menu/:itemId', wrap(updateBranchMenuItem));
ownerRouter.delete('/branches/:id/menu/:itemId', wrap(resetBranchMenuItem));
ownerRouter.post('/branches/:id/menu/copy-from/:otherId', wrap(copyBranchMenu));

// People signed up in the mobile app. They delete their own accounts; the owner can correct and freeze them.
ownerRouter.get('/app-users', wrap(listAppUsers));
ownerRouter.get('/app-users/:id', wrap(getAppUser));
ownerRouter.patch('/app-users/:id', wrap(updateAppUser));
ownerRouter.post('/app-users/:id/freeze', wrap(freezeAppUser));
ownerRouter.post('/app-users/:id/unfreeze', wrap(unfreezeAppUser));

ownerRouter.get('/workers', wrap(listWorkers));
ownerRouter.post('/workers', wrap(createWorker));
ownerRouter.patch('/workers/:id', wrap(updateWorker));
ownerRouter.delete('/workers/:id', wrap(deleteWorker));

// The same handlers the branch panel uses. The menu is chain-wide, so these
// need no branch at all — which is why they can hang off the owner router.
ownerRouter.get('/menu', wrap(listMenu));
ownerRouter.post('/menu', wrap(createMenuItem));
ownerRouter.get('/menu/:id', wrap(getMenuItem));
ownerRouter.get('/menu/:id/branches', wrap(itemAtBranches));
ownerRouter.patch('/menu/:id', wrap(updateMenuItem));
ownerRouter.delete('/menu/:id', wrap(deleteMenuItem));
ownerRouter.patch('/menu/:id/sizes/:sizeId', wrap(setSizeEnabled));

// `uploadImage` answers its own 400s for a rejected or oversized file.
ownerRouter.post('/menu/:id/image', uploadImage, wrap(setMenuImage));
ownerRouter.delete('/menu/:id/image', wrap(deleteMenuImage));

// The shop (docs/products.md): packaged goods, where they are sold, and stock.
// Counting stock at one branch goes through /api/admin with ?branchId, as staff do.
ownerRouter.get('/products', wrap(listProducts));
ownerRouter.post('/products', wrap(createProduct));
ownerRouter.get('/products/:id', wrap(getProduct));
ownerRouter.patch('/products/:id', wrap(updateProduct));
ownerRouter.delete('/products/:id', wrap(archiveProduct));
ownerRouter.post('/products/:id/restore', wrap(restoreProduct));
ownerRouter.post('/products/:id/images', uploadImage, wrap(addProductImage));
ownerRouter.delete('/products/:id/images', wrap(deleteProductImage));
ownerRouter.get('/products/:id/stock', wrap(productStock));
ownerRouter.get('/stock', wrap(stockMatrix));
ownerRouter.get('/stock/moves', wrap(listStockMoves));
ownerRouter.patch('/branches/:id/stock/:productId/:variantId', wrap(updateBranchStock));

// Turnover and statistics by date (docs/shop-cost-and-reports.md).
ownerRouter.get('/shop/turnover', wrap(getTurnover));
ownerRouter.get('/shop/stats', wrap(getStats));

// Loyalty points (docs/loyalty-points.md): the chain's rules and every change to a balance.
ownerRouter.get('/loyalty/settings', wrap(getLoyaltySettings));
ownerRouter.put('/loyalty/settings', wrap(updateLoyaltySettings));
ownerRouter.get('/loyalty/moves', wrap(listPointsMoves));
ownerRouter.get('/loyalty/mismatches', wrap(listPointsMismatches));
