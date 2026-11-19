import { useEffect, useState, type ReactNode } from 'react';
import { List, X, type Icon as PhosphorIcon } from '@phosphor-icons/react';
import { BrandMark } from './BrandMark';
import { LanguageSwitcher } from './LanguageSwitcher';
import { useT } from '../i18n/I18nContext';

export type ShellTab<K extends string> = {
  key: K;
  label: string;
  Icon: PhosphorIcon;
  /** A badge after the label; hidden when 0. */
  count?: number;
  /** Paint the badge in the accent colour (e.g. new orders waiting). */
  urgent?: boolean;
};

/**
 * The frame both apps share — staff (one branch) and owner (all branches).
 *
 * - ≥1100px: a full sidebar with labels.
 * - 760–1099px: an icon rail; labels show as tooltips.
 * - <760px: a top bar with a menu button; the sidebar slides in as a drawer.
 */
export function AppShell<K extends string>({
  badge,
  tabs,
  active,
  onSelect,
  footer,
  header,
  children,
}: {
  /** The small word after "Robusta" — Ops, Owner. */
  badge: string;
  tabs: ShellTab<K>[];
  active: K;
  onSelect: (key: K) => void;
  /** Extra buttons and cards above the language switcher. */
  footer?: ReactNode;
  header: { kicker: string; title: string; subtitle?: string; actions?: ReactNode };
  children: ReactNode;
}) {
  const { t } = useT();
  const [open, setOpen] = useState(false);

  // Escape closes the drawer; the page behind it does not scroll while open.
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && setOpen(false);
    document.addEventListener('keydown', onKey);
    document.body.classList.add('no-scroll');
    return () => {
      document.removeEventListener('keydown', onKey);
      document.body.classList.remove('no-scroll');
    };
  }, [open]);

  const pick = (key: K) => {
    onSelect(key);
    setOpen(false);
    window.scrollTo({ top: 0 });
  };

  const totalUrgent = tabs.reduce((a, tab) => a + (tab.urgent && tab.count ? tab.count : 0), 0);

  return (
    <div className={`shell${open ? ' is-open' : ''}`}>
      <div className="shell-topbar">
        <button className="shell-burger" onClick={() => setOpen(true)} aria-label={t('common.menu')} aria-expanded={open}>
          <List />
          {totalUrgent > 0 && <span className="shell-dot" aria-hidden />}
        </button>
        <BrandMark size={26} />
        <span className="shell-topbar-title">{header.title}</span>
      </div>

      <div className="shell-scrim" onClick={() => setOpen(false)} aria-hidden />

      <aside className="shell-side" aria-label="Robusta">
        <div className="shell-brand">
          <BrandMark size={30} />
          <span className="shell-brand-text">
            <strong>Robusta</strong>
            <small>{badge}</small>
          </span>
          <button className="shell-close" onClick={() => setOpen(false)} aria-label={t('common.close')}>
            <X />
          </button>
        </div>

        <nav className="shell-nav">
          {tabs.map(({ key, label, Icon, count, urgent }) => {
            const on = key === active;
            return (
              <button
                key={key}
                type="button"
                className={`shell-link${on ? ' is-active' : ''}`}
                aria-current={on ? 'page' : undefined}
                title={label}
                onClick={() => pick(key)}
              >
                <Icon className="shell-link-icon" weight={on ? 'fill' : 'regular'} />
                <span className="shell-link-label">{label}</span>
                {!!count && <span className={`shell-count${urgent ? ' is-urgent' : ''}`}>{count}</span>}
              </button>
            );
          })}
        </nav>

        <div className="shell-foot">
          {footer}
          <LanguageSwitcher />
        </div>
      </aside>

      <main className="shell-main">
        <header className="page-head">
          <div className="page-head-copy">
            <div className="page-kicker">{header.kicker}</div>
            <h1 className="page-title">{header.title}</h1>
            {header.subtitle && <p className="page-subtitle">{header.subtitle}</p>}
          </div>
          {header.actions && <div className="page-actions">{header.actions}</div>}
        </header>
        {children}
      </main>
    </div>
  );
}
