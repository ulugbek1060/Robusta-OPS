import { eskizProvider } from '../lib/sms.js';
import { normalizePhone } from '../lib/phone.js';

/**
 * Checks the Eskiz login in server/.env by sending one SMS:
 *
 *   npm run sms:test                     (dev, to the default test number)
 *   node dist/scripts/smsTest.js +998…   (on the VPS, after a build)
 *
 * A test-status Eskiz account delivers only its own test texts, so this sends
 * one of those; real OTP texts work once they are approved under Мои тексты.
 */
const DEFAULT_TEST_PHONE = '+998911641060';
const TEST_TEXT = 'Bu Eskiz dan test';

const phone = normalizePhone(process.argv[2] ?? DEFAULT_TEST_PHONE);
const sms = eskizProvider();
if (!sms) {
  console.error('ESKIZ_EMAIL and ESKIZ_PASSWORD are not set in server/.env');
  process.exit(1);
}
try {
  await sms.send(phone, TEST_TEXT);
  console.log(`Sent "${TEST_TEXT}" to +${phone}. It should arrive from 4546 within a minute.`);
} catch (err) {
  console.error((err as Error).message);
  process.exit(1);
}
