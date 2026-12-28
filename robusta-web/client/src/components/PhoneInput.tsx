import { useLayoutEffect, useRef, useState, type InputHTMLAttributes } from 'react';
import { useT } from '../i18n/I18nContext';
import { editPhone, isPhoneComplete, phoneFieldText, phoneValue } from '../lib/phone';

type Props = Omit<InputHTMLAttributes<HTMLInputElement>, 'value' | 'onChange' | 'type'> & {
  value: string;
  /** The formatted number, or '' while only the country code is there. */
  onChange: (phone: string) => void;
};

/**
 * A phone field that starts with +998 and groups the digits while typing. In a
 * form, a half-typed number (or an empty one, when `required`) stops the submit.
 */
export function PhoneInput({ value, onChange, required, ...rest }: Props) {
  const { t } = useT();
  const ref = useRef<HTMLInputElement>(null);
  const caret = useRef<number | null>(null);
  // A number saved in an odd shape long ago must not block saving the rest.
  const saved = useRef(value);
  const [, redraw] = useState(0);
  const text = phoneFieldText(value);

  useLayoutEffect(() => {
    const el = ref.current;
    if (!el) return;
    if (caret.current !== null) {
      el.setSelectionRange(caret.current, caret.current);
      caret.current = null;
    }
    const bad = value === '' ? required : value !== saved.current && !isPhoneComplete(value);
    el.setCustomValidity(bad ? t('common.phoneIncomplete') : '');
  });

  return (
    <input
      className="input"
      inputMode="tel"
      {...rest}
      ref={ref}
      type="tel"
      value={text}
      onChange={(e) => {
        const next = editPhone(text, e.target.value, e.target.selectionStart ?? e.target.value.length);
        caret.current = next.caret;
        onChange(phoneValue(next.text));
        // Also when the text ends up the same, so the caret is put back.
        redraw((n) => n + 1);
      }}
    />
  );
}
