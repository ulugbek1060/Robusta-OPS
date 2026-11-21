import { Router } from 'express';
import { ownerLogin, ownerLogout, ownerMe } from '../controllers/auth.controller.js';
import { requireOwner } from '../middleware/session.js';
import { wrap } from '../lib/asyncRoute.js';

/** The owner app's own sign-in surface, on its own cookie. */
export const ownerAuthRouter = Router();

ownerAuthRouter.post('/login', wrap(ownerLogin));
ownerAuthRouter.post('/logout', wrap(ownerLogout));
ownerAuthRouter.get('/me', requireOwner, wrap(ownerMe));
