import type { NextFunction, Request, RequestHandler, Response } from 'express';

/**
 * Express 4 does not catch a rejected promise from an `async` handler: it
 * escapes as an unhandled rejection, which Node treats as fatal and which the
 * error middleware never sees. One bad request could take the whole API down.
 *
 * Every route is registered through this, so a thrown error is forwarded to the
 * error handler and answered with a 500 instead.
 */
export function wrap(handler: (req: Request, res: Response, next: NextFunction) => unknown): RequestHandler {
  return (req, res, next) => {
    Promise.resolve(handler(req, res, next)).catch(next);
  };
}
