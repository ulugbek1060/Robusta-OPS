import { randomBytes } from 'node:crypto';
import { existsSync, mkdirSync, unlink } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import type { NextFunction, Request, Response } from 'express';
import multer from 'multer';

const here = path.dirname(fileURLToPath(import.meta.url));

/** server/uploads — beside the source tree, not inside it. */
export const UPLOAD_DIR = path.resolve(here, '../../uploads');

/** The public prefix these files are served under. */
export const UPLOAD_ROUTE = '/uploads';

const MAX_BYTES = 2 * 1024 * 1024;

const EXT_BY_MIME: Record<string, string> = {
  'image/jpeg': '.jpg',
  'image/png': '.png',
  'image/webp': '.webp',
};

// multer does not create the directory, so make sure it is there.
if (!existsSync(UPLOAD_DIR)) mkdirSync(UPLOAD_DIR, { recursive: true });

const storage = multer.diskStorage({
  destination: (_req, _file, cb) => cb(null, UPLOAD_DIR),
  // A random name, never the client's — an uploaded filename is untrusted
  // input and could otherwise traverse or overwrite.
  filename: (_req, file, cb) => cb(null, `${randomBytes(16).toString('hex')}${EXT_BY_MIME[file.mimetype] ?? ''}`),
});

const single = multer({
  storage,
  limits: { fileSize: MAX_BYTES, files: 1 },
  fileFilter: (_req, file, cb) => cb(null, Boolean(EXT_BY_MIME[file.mimetype])),
}).single('image');

/**
 * Accepts one image on the `image` field.
 *
 * multer reports a too-large or rejected file as an error, which would
 * otherwise surface as a 500 — these are the caller's mistake, so they come
 * back as 400 with something readable.
 */
export function uploadImage(req: Request, res: Response, next: NextFunction) {
  single(req, res, (err: unknown) => {
    if (!err) {
      next();
      return;
    }
    const code = (err as { code?: string }).code;
    const message =
      code === 'LIMIT_FILE_SIZE'
        ? 'That image is over 2MB. Choose a smaller one.'
        : code === 'LIMIT_FILE_COUNT'
          ? 'Upload one image at a time.'
          : 'Could not read that upload.';
    res.status(400).json({ error: message });
  });
}

/**
 * Deletes a file this API previously stored. Anything that is not one of our
 * own `/uploads/<name>` paths is left alone — an external URL is not ours to
 * remove, and the basename guard keeps a crafted value inside the directory.
 */
export function removeUploadedFile(imageUrl: unknown): void {
  if (typeof imageUrl !== 'string' || !imageUrl.startsWith(`${UPLOAD_ROUTE}/`)) return;
  const name = path.basename(imageUrl);
  if (!name || name === '.' || name === '..') return;
  unlink(path.join(UPLOAD_DIR, name), () => undefined);
}
