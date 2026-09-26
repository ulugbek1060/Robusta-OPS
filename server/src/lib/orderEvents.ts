import { EventEmitter } from 'node:events';
import type { Request, Response } from 'express';

/**
 * Tells open Live orders boards about tickets as they are placed or move on,
 * so a ticket from the mobile app shows up without anyone reloading.
 *
 * In-process only: this is enough while the API runs as a single process. More
 * than one instance would need a shared channel (Redis pub/sub, Mongo change
 * streams) in place of this emitter.
 */
const bus = new EventEmitter();
// One listener per open board; the default cap of 10 is a warning, not a limit.
bus.setMaxListeners(0);

const HEARTBEAT_MS = 25_000;

interface BranchScoped {
  branchId: string;
}

/** Announce a ticket that was just created or changed. */
export function publishOrder(order: BranchScoped | null | undefined): void {
  if (order) bus.emit(`order:${order.branchId}`, order);
}

/**
 * Holds the response open as a server-sent event stream of this branch's
 * tickets. Each event is the full ticket; the board replaces its copy by id.
 */
export function streamBranchOrders(req: Request, res: Response): void {
  const channel = `order:${req.branchId as string}`;

  res.set({
    'Content-Type': 'text/event-stream',
    'Cache-Control': 'no-cache, no-transform',
    Connection: 'keep-alive',
    // Stops nginx-style proxies from buffering the stream.
    'X-Accel-Buffering': 'no',
  });
  res.flushHeaders();
  res.write('retry: 3000\n\n');

  const send = (order: unknown) => res.write(`event: order\ndata: ${JSON.stringify(order)}\n\n`);
  // A comment line every so often keeps idle proxies from closing the socket.
  const heartbeat = setInterval(() => res.write(': ping\n\n'), HEARTBEAT_MS);

  bus.on(channel, send);
  req.on('close', () => {
    clearInterval(heartbeat);
    bus.off(channel, send);
  });
}
