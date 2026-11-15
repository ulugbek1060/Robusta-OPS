import { Router } from 'express';
import { requireOwner } from '../middleware/session.js';
import { wrap } from '../lib/asyncRoute.js';
import { uploadImage } from '../lib/upload.js';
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
  createMenuItem,
  deleteMenuImage,
  deleteMenuItem,
  getMenuItem,
  listMenu,
  setMenuImage,
  setSizeEnabled,
  updateMenuItem,
} from '../controllers/menu.controller.js';

/** Everything here is owner-only — the guard is applied to the whole router. */
export const ownerRouter = Router();

ownerRouter.use(requireOwner);

ownerRouter.get('/overview', wrap(ownerOverview));

ownerRouter.get('/branches', wrap(listBranches));
ownerRouter.post('/branches', wrap(createBranch));
ownerRouter.patch('/branches/:id', wrap(updateBranch));
ownerRouter.delete('/branches/:id', wrap(archiveBranch));

ownerRouter.get('/workers', wrap(listWorkers));
ownerRouter.post('/workers', wrap(createWorker));
ownerRouter.patch('/workers/:id', wrap(updateWorker));
ownerRouter.delete('/workers/:id', wrap(deleteWorker));

// The same handlers the branch panel uses. The menu is chain-wide, so these
// need no branch at all — which is why they can hang off the owner router.
ownerRouter.get('/menu', wrap(listMenu));
ownerRouter.post('/menu', wrap(createMenuItem));
ownerRouter.get('/menu/:id', wrap(getMenuItem));
ownerRouter.patch('/menu/:id', wrap(updateMenuItem));
ownerRouter.delete('/menu/:id', wrap(deleteMenuItem));
ownerRouter.patch('/menu/:id/sizes/:sizeId', wrap(setSizeEnabled));

// `uploadImage` answers its own 400s for a rejected or oversized file.
ownerRouter.post('/menu/:id/image', uploadImage, wrap(setMenuImage));
ownerRouter.delete('/menu/:id/image', wrap(deleteMenuImage));
