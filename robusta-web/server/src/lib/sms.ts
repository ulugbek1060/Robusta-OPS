import { env } from '../config/env.js';

export interface SmsProvider {
  send(phone: string, text: string): Promise<void>;
  /**
   * Development only: the OTP code is also returned in the response body so the
   * mobile app can be tested without a real SMS. A real gateway leaves this off.
   */
  exposesCode?: boolean;
}

/** Development only: prints the message instead of sending it. */
const consoleProvider: SmsProvider = {
  exposesCode: true,
  async send(phone, text) {
    console.log(`[sms:dev] to +${phone}: ${text}`);
  },
};

/**
 * Eskiz (notify.eskiz.uz; docs: documenter.getpostman.com/view/663428/RzfmES4z).
 *
 *   POST /auth/login          form email, password → { data: { token } }, valid 30 days
 *   POST /message/sms/send    form mobile_phone (998…), message, from → { id, status: 'waiting' }
 *
 * The token is kept in memory and fetched again when Eskiz answers 401, so an
 * expired one costs one extra request. Eskiz only delivers texts that match a
 * template approved in the cabinet (Мои тексты); a test account delivers only
 * its three test texts. A refused text comes back as an error here, which the
 * OTP route turns into a 502.
 */
export function eskizProvider(): SmsProvider | null {
  const { email, password, from, baseUrl } = env.eskiz;
  if (!email || !password) return null;
  let token: string | null = null;

  async function login(): Promise<string> {
    const body = new FormData();
    body.set('email', email);
    body.set('password', password);
    const res = await fetch(`${baseUrl}/auth/login`, { method: 'POST', body });
    const json = (await res.json().catch(() => null)) as { data?: { token?: string } } | null;
    if (!res.ok || !json?.data?.token) throw new Error(`Eskiz login failed (${res.status})`);
    return json.data.token;
  }

  async function post(phone: string, text: string, fresh: boolean): Promise<Response> {
    if (!token || fresh) token = await login();
    const body = new FormData();
    body.set('mobile_phone', phone);
    body.set('message', text);
    body.set('from', from);
    return fetch(`${baseUrl}/message/sms/send`, { method: 'POST', headers: { Authorization: `Bearer ${token}` }, body });
  }

  return {
    async send(phone, text) {
      let res = await post(phone, text, false);
      if (res.status === 401) res = await post(phone, text, true);
      const json = (await res.json().catch(() => null)) as { id?: string; status?: unknown; message?: unknown } | null;
      // Never log `text`: it holds the code.
      if (!res.ok || !json?.id) throw new Error(`Eskiz send failed (${res.status}): ${JSON.stringify(json?.message ?? json?.status ?? '')}`);
    },
  };
}

/**
 * The SMS gateway, or `null` when none is usable — callers answer 503 rather
 * than pretend a code was sent. The console provider is refused in production
 * so a real user's code can never end up in a log file.
 */
let eskiz: SmsProvider | null | undefined;
export function getSmsProvider(): SmsProvider | null {
  if (env.smsProvider === 'console') return env.nodeEnv === 'production' ? null : consoleProvider;
  if (env.smsProvider === 'eskiz') return (eskiz ??= eskizProvider());
  return null;
}
