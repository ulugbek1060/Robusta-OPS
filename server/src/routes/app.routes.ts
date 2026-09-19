import { Router } from 'express';
import { requireCustomer, requireProfile } from '../middleware/customerSession.js';
import { wrap } from '../lib/asyncRoute.js';
import { logout, requestOtp, verifyOtp } from '../controllers/appAuth.controller.js';
import { deleteMe, getMe, updateProfile } from '../controllers/appProfile.controller.js';
import { getMenuItem, listBranches, listMenu } from '../controllers/appCatalog.controller.js';
import { clearCart, getCart, putCart } from '../controllers/appCart.controller.js';
import { getMyOrder, listMyOrders, placeOrder } from '../controllers/appOrders.controller.js';

/**
 * The customer mobile app's API. Bearer-token auth, no cookies. Registration
 * and sign-in are one flow (phone + OTP); browsing the menu needs no account.
 */
export const appRouter = Router();

// Ordering needs a name on the ticket, so these also wait for the profile.
const ordering = [requireCustomer, requireProfile];

appRouter.post('/auth/otp/request', wrap(requestOtp));
appRouter.post('/auth/otp/verify', wrap(verifyOtp));
appRouter.post('/auth/logout', requireCustomer, wrap(logout));

appRouter.get('/me', requireCustomer, wrap(getMe));
appRouter.put('/me/profile', requireCustomer, wrap(updateProfile));
appRouter.delete('/me', requireCustomer, wrap(deleteMe));

appRouter.get('/branches', wrap(listBranches));
appRouter.get('/menu', wrap(listMenu));
appRouter.get('/menu/:id', wrap(getMenuItem));

appRouter.get('/cart', ordering, wrap(getCart));
appRouter.put('/cart', ordering, wrap(putCart));
appRouter.delete('/cart', ordering, wrap(clearCart));

appRouter.post('/orders', ordering, wrap(placeOrder));
appRouter.get('/orders', ordering, wrap(listMyOrders));
appRouter.get('/orders/:id', ordering, wrap(getMyOrder));

appRouter.use((_req, res) => {
  res.status(404).json({ error: 'Not found' });
});
