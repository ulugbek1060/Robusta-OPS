import { env } from '../config/env.js';

export interface SmsProvider {
  send(phone: string, text: string): Promise<void>;
}

/** Development only: prints the message instead of sending it. */
const consoleProvider: SmsProvider = {
  async send(phone, text) {
    console.log(`[sms:dev] to +${phone}: ${text}`);
  },
};

/**
 * The SMS gateway, or `null` when none is usable — callers answer 503 rather
 * than pretend a code was sent.
 *
 * To go live, add a provider here (one `send` method) and select it with
 * SMS_PROVIDER. The console provider is refused in production so a real user's
 * code can never end up in a log file.
 */
export function getSmsProvider(): SmsProvider | null {
  if (env.smsProvider === 'console') return env.nodeEnv === 'production' ? null : consoleProvider;
  return null;
}
