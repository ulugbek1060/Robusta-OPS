import 'dotenv/config';
import { normalizePhone } from '../lib/phone.js';

function required(name: string, fallback?: string): string {
  const v = process.env[name] ?? fallback;
  if (!v) throw new Error(`Missing required env var: ${name}`);
  return v;
}

export const env = {
  port: Number(process.env.PORT ?? 4100),
  mongodbUri: required('MONGODB_URI', 'mongodb://127.0.0.1:27017/robusta-crm'),
  // The owner's own phone and password, used by the owner app only. Staff never
  // use them — they sign in against their own worker record.
  ownerPhone: normalizePhone(required('OWNER_PHONE')),
  ownerPassword: required('OWNER_PASSWORD'),
  jwtSecret: required('JWT_SECRET'),
  nodeEnv: process.env.NODE_ENV ?? 'development',
  // How OTP codes reach a phone. Only 'console' (dev: the code is logged) is
  // built in — see lib/sms.ts for where a real gateway plugs in.
  smsProvider: process.env.SMS_PROVIDER ?? 'console',
  // How push notifications reach the app: 'console' (dev: logged) or 'fcm'.
  // See lib/push.ts.
  pushProvider: process.env.PUSH_PROVIDER ?? 'console',
  // The Firebase service-account key as a JSON string. When unset, 'fcm' falls
  // back to GOOGLE_APPLICATION_CREDENTIALS (a path to the key file).
  firebaseServiceAccount: process.env.FIREBASE_SERVICE_ACCOUNT ?? '',
  clientOrigin: process.env.CLIENT_ORIGIN ?? 'http://localhost:5183',
};
