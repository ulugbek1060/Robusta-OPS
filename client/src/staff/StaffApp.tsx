import { useCallback, useEffect, useState } from 'react';
import { staffApi } from '../lib/staffApi';
import { setActiveBranch } from '../lib/http';
import { UiProvider } from '../state/UiContext';
import { Toast } from '../components/Toast';
import { useT } from '../i18n/I18nContext';
import LandingPage from '../pages/LandingPage';
import PrivacyPage from '../pages/privacy/PrivacyPage';
import { AdminProvider } from '../pages/admin/AdminContext';
import AdminLayout from '../pages/admin/AdminLayout';
import type { StaffSession } from '../types/session';

/**
 * The staff app, served at `/`. A worker signs in and lands in their own
 * branch; there is no branch switcher and no owner code in this bundle.
 *
 * `/privacy` is served from this entry too (nginx falls back to index.html),
 * and shows the policy whether or not anyone is signed in.
 */
export default function StaffApp() {
  if (window.location.pathname.replace(/\/+$/, '') === '/privacy') return <PrivacyPage />;
  return <StaffShell />;
}

function StaffShell() {
  const { t } = useT();
  const [status, setStatus] = useState<'checking' | 'out' | 'in'>('checking');
  const [session, setSession] = useState<StaffSession | null>(null);

  const adopt = useCallback((s: StaffSession) => {
    setActiveBranch(s.branchId);
    setSession(s);
    setStatus('in');
  }, []);

  useEffect(() => {
    staffApi
      .me()
      .then(adopt)
      .catch(() => setStatus('out'));
  }, [adopt]);

  const logout = async () => {
    await staffApi.logout().catch(() => undefined);
    setActiveBranch(null);
    setSession(null);
    setStatus('out');
  };

  return (
    <UiProvider>
      <div style={{ minHeight: '100vh', background: 'var(--color-bg)', color: 'var(--color-text)' }}>
        {status === 'checking' && (
          <div style={{ padding: '60px 0', textAlign: 'center' }} className="text-muted">
            {t('common.loading')}
          </div>
        )}

        {status === 'out' && <LandingPage onSignedIn={adopt} />}

        {status === 'in' && session && (
          <AdminProvider key={session.branchId}>
            <AdminLayout onLogout={logout} />
          </AdminProvider>
        )}

        <Toast />
      </div>
    </UiProvider>
  );
}
