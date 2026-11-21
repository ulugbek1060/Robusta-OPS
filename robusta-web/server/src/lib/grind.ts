/**
 * How a bag of beans is ground for the customer (docs/products.md). `whole`
 * means it is handed over as beans. Only `beans` products offer a choice, and
 * only from the grinds the owner switched on for that product.
 */
export const GRIND_IDS = ['whole', 'espresso', 'moka', 'filter', 'french_press', 'turka'] as const;
export type GrindId = (typeof GRIND_IDS)[number];

export const GRIND_LABELS: Record<GrindId, { en: string; ru: string; uz: string }> = {
  whole: { en: 'Whole beans', ru: 'В зёрнах', uz: 'Donacha' },
  espresso: { en: 'For espresso', ru: 'Под эспрессо', uz: 'Espresso uchun' },
  moka: { en: 'For moka pot', ru: 'Для гейзерной кофеварки', uz: 'Geyzer uchun' },
  filter: { en: 'For filter', ru: 'Под фильтр', uz: 'Filtr uchun' },
  french_press: { en: 'For French press', ru: 'Для френч-пресса', uz: 'French press uchun' },
  turka: { en: 'For turka', ru: 'Для турки', uz: 'Turka uchun' },
};

/** Grinding takes the barista a moment; whole beans come straight off the shelf. */
export const GRIND_EXTRA_MINUTES = 3;

export function isGrindId(v: unknown): v is GrindId {
  return typeof v === 'string' && (GRIND_IDS as readonly string[]).includes(v);
}

export function grindView(id: GrindId) {
  return { id, label: GRIND_LABELS[id].en, labels: GRIND_LABELS[id] };
}
