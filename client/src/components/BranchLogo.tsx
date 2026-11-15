import type { Branch } from '../types/branch';

/** The branch's round logo, or its first letter on a tinted disc when it has none. */
export function BranchLogo({ branch, size, style }: { branch: Pick<Branch, 'name' | 'logoUrl'>; size: number; style?: React.CSSProperties }) {
  return (
    <div
      style={{
        width: size,
        height: size,
        borderRadius: '50%',
        overflow: 'hidden',
        flexShrink: 0,
        display: 'grid',
        placeItems: 'center',
        background: 'var(--color-accent-100)',
        color: 'var(--color-accent)',
        fontFamily: 'var(--font-heading)',
        fontSize: size * 0.42,
        ...style,
      }}
    >
      {branch.logoUrl ? <img src={branch.logoUrl} alt={branch.name} style={{ width: '100%', height: '100%', objectFit: 'cover' }} /> : branch.name.trim().charAt(0).toUpperCase()}
    </div>
  );
}
