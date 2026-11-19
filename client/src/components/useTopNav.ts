import { useEffect, useRef, type RefObject } from 'react';

/**
 * The shell's tab list. Below 1000px it is a sideways-scrolling row (see
 * `.ad-side-nav` in global.css). This keeps the active tab in view and marks
 * which edges have more tabs past them, so the row shows that it scrolls.
 * Pass the active tab so the row follows it.
 */
export function useTopNav(active: string): RefObject<HTMLElement> {
  const ref = useRef<HTMLElement>(null);

  useEffect(() => {
    const nav = ref.current;
    if (!nav) return;
    const mark = () => {
      const more = nav.scrollWidth - nav.clientWidth > 1;
      nav.classList.toggle('has-more-start', more && nav.scrollLeft > 1);
      nav.classList.toggle('has-more-end', more && nav.scrollLeft < nav.scrollWidth - nav.clientWidth - 1);
    };
    mark();
    nav.addEventListener('scroll', mark, { passive: true });
    const resized = new ResizeObserver(mark);
    resized.observe(nav);
    return () => {
      nav.removeEventListener('scroll', mark);
      resized.disconnect();
    };
  }, []);

  useEffect(() => {
    const nav = ref.current;
    const tab = nav?.querySelector<HTMLElement>('.is-active');
    if (!nav || !tab || nav.scrollWidth <= nav.clientWidth) return;
    // Scroll the row itself, not the page.
    const left = tab.offsetLeft - nav.offsetLeft - (nav.clientWidth - tab.offsetWidth) / 2;
    nav.scrollTo({ left: Math.max(0, left), behavior: 'smooth' });
  }, [active]);

  return ref;
}
