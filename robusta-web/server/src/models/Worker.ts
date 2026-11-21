import { Schema, model, type InferSchemaType } from 'mongoose';
import mongoosePaginate from 'mongoose-paginate-v2';
import bcrypt from 'bcryptjs';

export const WORKER_ROLES = ['manager', 'barista'] as const;
export type WorkerRole = (typeof WORKER_ROLES)[number];

const BCRYPT_ROUNDS = 10;

/**
 * A member of staff. Signs in with their phone number and a password, and
 * lands in the one branch they are assigned to — `branchId` is the whole of
 * their access, and it is read from their session rather than the request.
 */
const workerSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    name: { type: String, required: true },
    // The login identifier, so it has to be unique across every branch —
    // stored digits-only (see lib/phone) so formatting never breaks a sign-in.
    phone: { type: String, required: true, unique: true },
    passwordHash: { type: String, required: true },
    role: { type: String, enum: WORKER_ROLES, required: true, default: 'barista' },
    branchId: { type: String, required: true, index: true },
    active: { type: Boolean, required: true, default: true },
    createdAt: { type: Date, default: () => new Date() },
  },
  { versionKey: false }
);

export type WorkerDoc = InferSchemaType<typeof workerSchema>;

workerSchema.plugin(mongoosePaginate);

export const Worker = model('Worker', workerSchema);

/** Never let the hash reach a response — every read of a worker uses this. */
export const WORKER_PROJECTION = { _id: 0, passwordHash: 0 } as const;

export function hashPassword(plain: string): Promise<string> {
  return bcrypt.hash(plain, BCRYPT_ROUNDS);
}

export function verifyPassword(plain: string, hash: string): Promise<boolean> {
  return bcrypt.compare(plain, hash);
}
