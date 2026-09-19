import 'dotenv/config';

function required(name: string, fallback?: string): string {
  const v = process.env[name] ?? fallback;
  if (!v) throw new Error(`Missing required env var: ${name}`);
  return v;
}

export const env = {
  port: Number(process.env.PORT ?? 4100),
  mongodbUri: required('MONGODB_URI', 'mongodb://127.0.0.1:27017/robusta-crm'),
  // The owner's own password, used by the owner app only. Staff never use it —
  // they sign in with their phone number against their own worker record.
  ownerPassword: required('OWNER_PASSWORD'),
  jwtSecret: required('JWT_SECRET'),
  nodeEnv: process.env.NODE_ENV ?? 'development',
  // How OTP codes reach a phone. Only 'console' (dev: the code is logged) is
  // built in — see lib/sms.ts for where a real gateway plugs in.
  smsProvider: process.env.SMS_PROVIDER ?? 'console',
  clientOrigin: process.env.CLIENT_ORIGIN ?? 'http://localhost:5183',
};
