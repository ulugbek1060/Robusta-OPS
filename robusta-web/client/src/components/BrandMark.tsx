/**
 * The Robusta cup badge. Decorative: every place it appears also spells out
 * "Robusta" next to it, so screen readers skip the image.
 */
export function BrandMark({ size }: { size: number }) {
  return <img src="/robusta-badge.svg" alt="" width={size} height={size} className="shrink-0" style={{ display: 'block' }} />;
}
