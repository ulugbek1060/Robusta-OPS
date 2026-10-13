/**
 * A phone frame around a real screenshot of the customer app (files in
 * `public/screens/`). The screenshots already carry the iOS status bar, so the
 * frame only adds the bezel and the island.
 */
export function PhoneMockup({ src, alt, className }: { src: string; alt: string; className?: string }) {
  return (
    <div className={`phone ${className ?? ''}`}>
      <div className="phone-screen">
        <img src={src} alt={alt} width={600} height={1304} loading="eager" decoding="async" />
        <div className="phone-notch" aria-hidden="true" />
      </div>
    </div>
  );
}
