import express from 'express';
import cors from 'cors';
import cookieParser from 'cookie-parser';
import { env } from './config/env.js';
import { connectDb } from './config/db.js';
import { UPLOAD_DIR, UPLOAD_ROUTE } from './lib/upload.js';
import { ownerAuthRouter } from './routes/ownerAuth.routes.js';
import { staffAuthRouter } from './routes/staffAuth.routes.js';
import { ownerRouter } from './routes/owner.routes.js';
import { adminRouter } from './routes/admin.routes.js';
import { appRouter } from './routes/app.routes.js';
import { syncTicketCounter } from './lib/ticketIds.js';
import { startExpirySweep } from './lib/orderAcceptance.js';
import { localize } from './lib/i18n.js';
import { openExistingBalances } from './lib/points.js';

async function main() {
  await connectDb();
  await syncTicketCounter();
  // Balances from before the points history existed get their opening entry.
  const opened = await openExistingBalances();
  if (opened) console.log(`[points] opened history for ${opened} customers`);
  startExpirySweep();

  const app = express();
  app.use(cors({ origin: env.clientOrigin, credentials: true }));
  app.use(express.json());
  app.use(cookieParser());
  // Error messages in the caller's language (Accept-Language or ?lang=).
  app.use(localize);

  app.get('/api/health', (_req, res) => res.json({ ok: true }));

  // Menu photos. Names are random and never reused, so these can be cached
  // hard — a changed photo is a different file.
  app.use(UPLOAD_ROUTE, express.static(UPLOAD_DIR, { maxAge: '1y', immutable: true }));
  // A deleted or mistyped photo is a missing file, not a server fault. Without
  // this it falls through to the error handler and comes back as a 500.
  app.use(UPLOAD_ROUTE, (_req, res) => {
    res.status(404).json({ error: 'Image not found' });
  });

  // Two separate sign-in surfaces, each on its own cookie.
  app.use('/api/owner-auth', ownerAuthRouter);
  app.use('/api/staff-auth', staffAuthRouter);

  // Branch, staff and menu management — owner cookie only.
  app.use('/api/owner', ownerRouter);
  // The inside of one branch — scoped to a single filial per request.
  app.use('/api/admin', adminRouter);
  // The customer mobile app — bearer token, not a cookie.
  app.use('/api/app', appRouter);

  app.use((err: unknown, _req: express.Request, res: express.Response, _next: express.NextFunction) => {
    console.error(err);
    const message = err instanceof Error ? err.message : 'Something went wrong';
    res.status(500).json({ error: message });
  });

  app.listen(env.port, () => {
    console.log(`[server] listening on http://localhost:${env.port}`);
  });
}

main().catch((err) => {
  console.error('[server] failed to start', err);
  process.exit(1);
});
