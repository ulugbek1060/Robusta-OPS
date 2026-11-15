import { useEffect, useRef, useState } from 'react';
import { Image as ImageIcon } from '@phosphor-icons/react';
import { useT } from '../i18n/I18nContext';

const MAX_BYTES = 2 * 1024 * 1024;

/** What saving does with the image: leave it, replace it with a chosen file, or remove it. */
export type PickedImage = { kind: 'keep' } | { kind: 'new'; file: File } | { kind: 'remove' };

/**
 * A picture chosen in a form and uploaded on save. `cover` is a wide 16:9
 * preview (a background photo); `logo` a round one.
 */
export function ImagePick({
  shape,
  label,
  hint,
  saved,
  value,
  onChange,
  onError,
}: {
  shape: 'cover' | 'logo';
  label: string;
  hint?: string;
  /** The image already stored, if any. */
  saved: string;
  value: PickedImage;
  onChange: (next: PickedImage) => void;
  onError: (message: string) => void;
}) {
  const { t } = useT();
  const input = useRef<HTMLInputElement>(null);
  const [preview, setPreview] = useState('');

  // A preview URL holds the file in memory until revoked.
  useEffect(() => {
    if (value.kind !== 'new') {
      setPreview('');
      return;
    }
    const url = URL.createObjectURL(value.file);
    setPreview(url);
    return () => URL.revokeObjectURL(url);
  }, [value]);

  const choose = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (input.current) input.current.value = '';
    if (!file) return;
    if (file.size > MAX_BYTES) {
      onError(t('menuForm.tooBig'));
      return;
    }
    onError('');
    onChange({ kind: 'new', file });
  };

  const shown = value.kind === 'new' ? preview : value.kind === 'remove' ? '' : saved;
  const box: React.CSSProperties =
    shape === 'cover'
      ? { width: 168, aspectRatio: '16 / 9', borderRadius: 'var(--radius-md)' }
      : { width: 64, height: 64, borderRadius: '50%' };

  return (
    <div style={{ display: 'flex', gap: 12, alignItems: 'center' }}>
      <div
        style={{
          ...box,
          flexShrink: 0,
          overflow: 'hidden',
          background: 'var(--color-neutral-900)',
          display: 'grid',
          placeItems: 'center',
          cursor: 'pointer',
        }}
        onClick={() => input.current?.click()}
        title={t('image.choose')}
      >
        {shown ? <img src={shown} alt={label} style={{ width: '100%', height: '100%', objectFit: 'cover' }} /> : <ImageIcon style={{ fontSize: 22, opacity: 0.45 }} />}
      </div>
      <div style={{ display: 'flex', flexDirection: 'column', gap: 6, minWidth: 0 }}>
        <div style={{ fontSize: 13, fontWeight: 600 }}>{label}</div>
        <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
          <input ref={input} type="file" accept="image/jpeg,image/png,image/webp" onChange={choose} style={{ display: 'none' }} />
          <button className="btn btn-secondary" type="button" onClick={() => input.current?.click()}>
            {shown ? t('image.replace') : t('image.choose')}
          </button>
          {shown && (
            <button className="btn btn-ghost" type="button" onClick={() => onChange(saved ? { kind: 'remove' } : { kind: 'keep' })}>
              {t('common.remove')}
            </button>
          )}
        </div>
        {hint && (
          <div className="text-muted" style={{ fontSize: 12 }}>
            {hint}
          </div>
        )}
      </div>
    </div>
  );
}
