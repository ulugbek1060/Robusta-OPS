import { CheckCircle } from '@phosphor-icons/react';
import { useUi } from '../state/UiContext';

export function Toast() {
  const { toast } = useUi();
  if (!toast) return null;
  return (
    <div className="toast" role="status">
      <CheckCircle weight="fill" style={{ color: 'var(--color-accent)', fontSize: 16 }} />
      {toast}
    </div>
  );
}
