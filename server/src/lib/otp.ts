import { createHmac, randomInt, timingSafeEqual } from 'crypto';
import { env } from '../config/env.js';

export const OTP_LENGTH = 6;
export const OTP_TTL_SECONDS = 120;
/** Guesses allowed per code, right or wrong. */
export const OTP_MAX_ATTEMPTS = 5;
/** Minimum gap between two codes to the same phone. */
export const OTP_RESEND_SECONDS = 60;
/** Codes per phone per rolling hour. */
export const OTP_MAX_PER_HOUR = 5;

export function generateCode(): string {
  return String(randomInt(0, 10 ** OTP_LENGTH)).padStart(OTP_LENGTH, '0');
}

/**
 * Keyed with the server secret and bound to the phone, so a leaked database row
 * cannot be brute-forced offline (only 10^6 codes) and one phone's hash is
 * useless for another.
 */
export function hashCode(phone: string, code: string): string {
  return createHmac('sha256', env.jwtSecret).update(`${phone}:${code}`).digest('hex');
}

export function hashesMatch(a: string, b: string): boolean {
  const x = Buffer.from(a, 'hex');
  const y = Buffer.from(b, 'hex');
  return x.length === y.length && timingSafeEqual(x, y);
}
