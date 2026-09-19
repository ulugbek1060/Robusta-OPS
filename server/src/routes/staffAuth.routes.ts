import { Router } from 'express';
import { staffLogin, staffLogout, staffMe } from '../controllers/auth.controller.js';
import { requireStaff } from '../middleware/session.js';
import { wrap } from '../lib/asyncRoute.js';

/** The staff app's sign-in surface — phone number + password. */
export const staffAuthRouter = Router();

staffAuthRouter.post('/login', wrap(staffLogin));
staffAuthRouter.post('/logout', wrap(staffLogout));
staffAuthRouter.get('/me', requireStaff, wrap(staffMe));
