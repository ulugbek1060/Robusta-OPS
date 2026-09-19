import { CheckCircle } from '@phosphor-icons/react';
import { useUi } from '../state/UiContext';

export function Toast() {
  const { toast } = useUi();
  if (!toast) return null;
  return (
    <div
      style={{
        position: 'fixed',
        bottom: 24,
        left: '50%',
        transform: 'translateX(-50%)',
        zIndex: 99,
        background: 'var(--color-surface)',
        boxShadow: 'var(--shadow-lg)',
        borderRadius: 999,
        padding: '11px 20px',
        fontSize: 14,
        display: 'flex',
        alignItems: 'center',
        gap: 10,
        animation: 'adFade .22s ease both',
      }}
    >
      <CheckCircle weight="fill" style={{ color: 'var(--color-accent)', fontSize: 16 }} />
      {toast}
    </div>
  );
}
