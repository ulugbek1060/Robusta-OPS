import { Router } from 'express';
import { requireBranch } from '../middleware/session.js';
import { wrap } from '../lib/asyncRoute.js';
import { getStats, getTurnover } from '../controllers/shopReports.controller.js';
import { createOrder, getOrder, listOrders, updateOrderStatus } from '../controllers/orders.controller.js';
import { createMenuItem, deleteMenuImage, deleteMenuItem, listMenu, setMenuImage, setSizeEnabled, updateMenuItem } from '../controllers/menu.controller.js';
import { uploadImage } from '../lib/upload.js';
import { adjustPoints, getCustomer, listCustomers, updateCustomer } from '../controllers/customers.controller.js';
import { analyticsSummary } from '../controllers/analytics.controller.js';
import { getStore, updateStore } from '../controllers/store.controller.js';
import { streamBranchOrders } from '../lib/orderEvents.js';
import { findByBarcode, listShelf, moveShelf, receiveBatch, setCost } from '../controllers/stock.controller.js';
import { listStockMoves } from '../controllers/products.controller.js';
import { getLoyaltySettings, listPointsMoves } from '../controllers/loyalty.controller.js';

/**
 * The inside of one branch. `requireBranch` pins every route below to a single
 * filial — a worker's own, or the one the owner is inspecting — so no handler
 * here can read across branches.
 */
export const adminRouter = Router();

adminRouter.use(requireBranch);

adminRouter.get('/orders', wrap(listOrders));
adminRouter.post('/orders', wrap(createOrder));
// Before '/orders/:id', or 'stream' would be read as a ticket id.
adminRouter.get('/orders/stream', streamBranchOrders);
adminRouter.get('/orders/:id', wrap(getOrder));
adminRouter.patch('/orders/:id/status', wrap(updateOrderStatus));

adminRouter.get('/menu', wrap(listMenu));
adminRouter.post('/menu', wrap(createMenuItem));
adminRouter.patch('/menu/:id', wrap(updateMenuItem));
adminRouter.delete('/menu/:id', wrap(deleteMenuItem));
// The item's photo, as in the owner panel (field `image`).
adminRouter.post('/menu/:id/image', uploadImage, wrap(setMenuImage));
adminRouter.delete('/menu/:id/image', wrap(deleteMenuImage));
// Switch one size (S/M/L) on or off, like the item's own availability.
adminRouter.patch('/menu/:id/sizes/:sizeId', wrap(setSizeEnabled));

adminRouter.get('/customers', wrap(listCustomers));
adminRouter.get('/customers/:id', wrap(getCustomer));
adminRouter.patch('/customers/:id', wrap(updateCustomer));
adminRouter.post('/customers/:id/points', wrap(adjustPoints));
// This branch's points history; `?customerId=` for one customer's (docs/loyalty-points.md).
adminRouter.get('/loyalty/moves', wrap(listPointsMoves));
adminRouter.get('/loyalty/settings', wrap(getLoyaltySettings));

adminRouter.get('/analytics/summary', wrap(analyticsSummary));

adminRouter.get('/store', wrap(getStore));
adminRouter.put('/store', wrap(updateStore));

// The shelf (docs/products.md): what this branch has of the shop's products.
adminRouter.get('/products', wrap(listShelf));
adminRouter.get('/products/by-barcode/:code', wrap(findByBarcode));
adminRouter.post('/stock/receive', wrap(moveShelf('receive')));
adminRouter.post('/stock/writeoff', wrap(moveShelf('writeoff')));
adminRouter.post('/stock/adjust', wrap(moveShelf('adjust')));
adminRouter.post('/stock/receive-batch', wrap(receiveBatch));
// Owner only: correct a variant's average cost here.
adminRouter.post('/stock/cost', wrap(setCost));
adminRouter.get('/stock/moves', wrap(listStockMoves));

// Turnover and statistics by date (docs/shop-cost-and-reports.md).
adminRouter.get('/shop/turnover', wrap(getTurnover));
adminRouter.get('/shop/stats', wrap(getStats));
