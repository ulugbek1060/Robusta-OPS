import { Router } from 'express';
import { requireCustomer, requireProfile, requireShopper } from '../middleware/customerSession.js';
import { wrap } from '../lib/asyncRoute.js';
import { confirmDeletion, logout, requestDeletionCode, requestOtp, startGuest, verifyOtp } from '../controllers/appAuth.controller.js';
import { deleteMe, getMe, getSession, updateProfile } from '../controllers/appProfile.controller.js';
import { getBranch, getMenuItem, listBranches, listMenu, listTopSellers } from '../controllers/appCatalog.controller.js';
import { clearCart, getCart, putCart, setCartBranch } from '../controllers/appCart.controller.js';
import { getMyOrder, listMyOrders, placeOrder } from '../controllers/appOrders.controller.js';
import { getShopProduct, listShopProducts, shopCategories, shopProductBranches } from '../controllers/appShop.controller.js';
import { listAppBanners } from '../controllers/banners.controller.js';
import { registerPushToken, unregisterPushToken } from '../controllers/appPush.controller.js';

/**
 * The customer mobile app's API. Bearer-token auth, no cookies. Registration
 * and sign-in are one flow (phone + OTP). Nothing requires an account, though:
 * the menu is open, and a guest token (POST /auth/guest) unlocks the cart and
 * ordering. Only the profile is for signed-in customers alone.
 */
export const appRouter = Router();

// A guest token or a customer token. A customer must also have finished the
// profile (their ticket needs a name); a guest gives a name at checkout instead.
const shopping = [requireShopper, requireProfile];

appRouter.post('/auth/guest', wrap(startGuest));
appRouter.post('/auth/otp/request', wrap(requestOtp));
appRouter.post('/auth/otp/verify', wrap(verifyOtp));
// The website's account deletion page, for people without the app.
appRouter.post('/account/delete/request', wrap(requestDeletionCode));
appRouter.post('/account/delete/confirm', wrap(confirmDeletion));
appRouter.post('/auth/logout', requireCustomer, wrap(logout));

appRouter.get('/session', requireShopper, wrap(getSession));

appRouter.get('/me', requireCustomer, wrap(getMe));
appRouter.put('/me/profile', requireCustomer, wrap(updateProfile));
appRouter.delete('/me', requireCustomer, wrap(deleteMe));

appRouter.get('/branches', wrap(listBranches));
appRouter.get('/branches/:id', wrap(getBranch));
appRouter.get('/banners', wrap(listAppBanners));
appRouter.get('/menu', wrap(listMenu));
// Before '/menu/:id', or 'top' would be read as an item id.
appRouter.get('/menu/top', wrap(listTopSellers));
appRouter.get('/menu/:id', wrap(getMenuItem));

// The shop: packaged coffee from the shelf (docs/products.md). Open like the menu.
appRouter.get('/shop/categories', wrap(shopCategories));
appRouter.get('/shop/products', wrap(listShopProducts));
appRouter.get('/shop/products/:id', wrap(getShopProduct));
appRouter.get('/shop/products/:id/branches', wrap(shopProductBranches));

appRouter.get('/cart', shopping, wrap(getCart));
appRouter.put('/cart', shopping, wrap(putCart));
appRouter.put('/cart/branch', shopping, wrap(setCartBranch));
appRouter.delete('/cart', shopping, wrap(clearCart));

appRouter.post('/orders', shopping, wrap(placeOrder));
appRouter.get('/orders', shopping, wrap(listMyOrders));
appRouter.get('/orders/:id', shopping, wrap(getMyOrder));

appRouter.put('/push/token', requireShopper, wrap(registerPushToken));
appRouter.delete('/push/token', requireShopper, wrap(unregisterPushToken));

appRouter.use((_req, res) => {
  res.status(404).json({ error: 'Not found' });
});
