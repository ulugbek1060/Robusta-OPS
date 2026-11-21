import { useCallback, useEffect, useState } from 'react';
import { ownerApi } from '../lib/ownerApi';
import { setActiveBranch } from '../lib/http';
import { UiProvider } from '../state/UiContext';
import { Toast } from '../components/Toast';
import { useT } from '../i18n/I18nContext';
import OwnerLogin from './OwnerLogin';
import { OwnerProvider } from '../pages/owner/OwnerContext';
import OwnerPanel from '../pages/owner/OwnerPanel';
import { AdminProvider } from '../pages/admin/AdminContext';
import AdminLayout from '../pages/admin/AdminLayout';
import type { OwnerSession } from '../types/session';
import type { Branch } from '../types/branch';

/**
 * The owner app, served at `/owner` on its own cookie. Because the session is
 * separate from the staff one, this can be open in a tab alongside a signed-in
 * worker without either disturbing the other.
 */
export default function OwnerApp() {
  const { t } = useT();
  const [status, setStatus] = useState<'checking' | 'out' | 'in'>('checking');
  const [session, setSession] = useState<OwnerSession | null>(null);
  /** Set only while the owner is inside one branch's panel. */
  const [visiting, setVisiting] = useState<Branch | null>(null);

  const adopt = useCallback((s: OwnerSession) => {
    setActiveBranch(null);
    setSession(s);
    setVisiting(null);
    setStatus('in');
  }, []);

  useEffect(() => {
    ownerApi
      .me()
      .then(adopt)
      .catch(() => setStatus('out'));
  }, [adopt]);

  const logout = async () => {
    await ownerApi.logout().catch(() => undefined);
    setActiveBranch(null);
    setSession(null);
    setVisiting(null);
    setStatus('out');
  };

  const openBranch = (branch: Branch) => {
    setActiveBranch(branch.id);
    setVisiting(branch);
  };

  const leaveBranch = () => {
    setActiveBranch(null);
    setVisiting(null);
  };

  return (
    <UiProvider>
      <div style={{ minHeight: '100vh', background: 'var(--color-bg)', color: 'var(--color-text)' }}>
        {status === 'checking' && (
          <div style={{ padding: '60px 0', textAlign: 'center' }} className="text-muted">
            {t('common.loading')}
          </div>
        )}

        {status === 'out' && <OwnerLogin onSignedIn={adopt} />}

        {status === 'in' && session && !visiting && (
          <OwnerProvider>
            <OwnerPanel onLogout={logout} onOpenBranch={openBranch} />
          </OwnerProvider>
        )}

        {status === 'in' && session && visiting && (
          <AdminProvider key={visiting.id}>
            <AdminLayout onLogout={logout} onBackToOwner={leaveBranch} />
          </AdminProvider>
        )}

        <Toast />
      </div>
    </UiProvider>
  );
}
