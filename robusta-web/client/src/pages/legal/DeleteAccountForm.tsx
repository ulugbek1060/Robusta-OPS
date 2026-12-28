import { useEffect, useState, type FormEvent } from 'react';
import { CheckCircle } from '@phosphor-icons/react';
import { ApiError, errorMessage, request } from '../../lib/http';
import { useT } from '../../i18n/I18nContext';
import { PhoneInput } from '../../components/PhoneInput';
import { formatPhone, isPhoneComplete } from '../../lib/phone';

type Step = { kind: 'phone' } | { kind: 'code'; phone: string } | { kind: 'done'; deleted: boolean };

/**
 * Deleting an app account without the app: the number, an SMS code, a
 * confirmation. The server removes exactly what the app's own button removes
 * (POST /api/app/account/delete/request, then /confirm).
 */
export default function DeleteAccountForm() {
  const { t } = useT();
  const [step, setStep] = useState<Step>({ kind: 'phone' });
  const [typed, setTyped] = useState('');
  const [code, setCode] = useState('');
  const [agreed, setAgreed] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [wait, setWait] = useState(0);

  useEffect(() => {
    if (wait <= 0) return;
    const timer = setTimeout(() => setWait((s) => s - 1), 1000);
    return () => clearTimeout(timer);
  }, [wait]);

  const fail = (err: unknown) => {
    setError(errorMessage(err, t('common.somethingWrong')));
    // A "wait before asking again" refusal says how long; count it down.
    if (err instanceof ApiError && err.status === 429) {
      const after = (err.body as { retryAfterSec?: number } | undefined)?.retryAfterSec;
      if (after && after < 600) setWait(after);
    }
  };

  const sendCode = async (phone: string) => {
    setBusy(true);
    setError('');
    try {
      const r = await request<{ resendAfterSeconds: number }>('/app/account/delete/request', {
        method: 'POST',
        body: JSON.stringify({ phone }),
      });
      setStep({ kind: 'code', phone });
      setCode('');
      setWait(r.resendAfterSeconds);
    } catch (err) {
      fail(err);
    } finally {
      setBusy(false);
    }
  };

  const onPhone = (e: FormEvent) => {
    e.preventDefault();
    void sendCode(typed);
  };

  const onConfirm = async (e: FormEvent) => {
    e.preventDefault();
    if (step.kind !== 'code') return;
    setBusy(true);
    setError('');
    try {
      const r = await request<{ deleted: boolean }>('/app/account/delete/confirm', {
        method: 'POST',
        body: JSON.stringify({ phone: step.phone, code }),
      });
      setStep({ kind: 'done', deleted: r.deleted });
    } catch (err) {
      fail(err);
    } finally {
      setBusy(false);
    }
  };

  if (step.kind === 'done') {
    return (
      <div className="pp-delete pp-delete-done" role="status">
        <CheckCircle size={28} weight="fill" aria-hidden />
        <p>{t(step.deleted ? 'delete.form.done' : 'delete.form.none')}</p>
      </div>
    );
  }

  return (
    <section className="pp-delete" aria-labelledby="delete-form-title">
      <h2 id="delete-form-title">{t('delete.form.title')}</h2>

      {step.kind === 'phone' && (
        <form onSubmit={onPhone}>
          <label className="field">
            <span>{t('delete.form.phone')}</span>
            <PhoneInput required autoComplete="tel" value={typed} onChange={setTyped} />
          </label>
          <button className="btn btn-primary" disabled={busy || !isPhoneComplete(typed) || wait > 0}>
            {wait > 0 ? t('delete.form.resendIn', { s: wait }) : t('delete.form.send')}
          </button>
        </form>
      )}

      {step.kind === 'code' && (
        <form onSubmit={onConfirm}>
          <p>{t('delete.form.sent', { phone: formatPhone(step.phone) })}</p>
          <label className="field">
            <span>{t('delete.form.code')}</span>
            <input
              className="input pp-delete-code"
              inputMode="numeric"
              autoComplete="one-time-code"
              maxLength={6}
              value={code}
              onChange={(e) => setCode(e.target.value.replace(/\D/g, ''))}
              required
            />
          </label>
          <label className="pp-delete-check">
            <input type="checkbox" checked={agreed} onChange={(e) => setAgreed(e.target.checked)} />
            <span>{t('delete.form.confirm')}</span>
          </label>
          <div className="pp-delete-actions">
            <button className="btn btn-danger" disabled={busy || code.length !== 6 || !agreed}>
              {t('delete.form.delete')}
            </button>
            <button type="button" className="btn btn-ghost" disabled={busy || wait > 0} onClick={() => void sendCode(step.phone)}>
              {wait > 0 ? t('delete.form.resendIn', { s: wait }) : t('delete.form.resend')}
            </button>
            <button
              type="button"
              className="btn btn-ghost"
              disabled={busy}
              onClick={() => {
                setStep({ kind: 'phone' });
                setError('');
              }}
            >
              {t('delete.form.change')}
            </button>
          </div>
        </form>
      )}

      {error && (
        <p className="pp-delete-error" role="alert">
          {error}
        </p>
      )}
    </section>
  );
}
