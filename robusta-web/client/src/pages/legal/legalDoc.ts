import type { Lang } from '../../i18n/lang';

/** Where people write about their data or an order. Change it here and every page and language follows. */
export const CONTACT = {
  email: 'robustauz@gmail.com',
  // Display form; `tel:` links strip the spaces.
  phone: '+998 97 766 58 53',
  site: 'robusta.uz',
};

/** The public URLs of the legal documents — the mobile app links to these too. */
export const LEGAL_PATHS = { privacy: '/privacy-policy', terms: '/terms-of-use', deletion: '/delete-account' } as const;

export interface LegalSection {
  heading: string;
  paragraphs?: string[];
  list?: string[];
}

/** One legal document in one language. */
export interface LegalDoc {
  title: string;
  updatedLabel: string;
  intro: string;
  sections: LegalSection[];
  contactHeading: string;
  contactLabel: string;
  emailLabel: string;
  phoneLabel: string;
  siteLabel: string;
}

/** A document in every interface language, and the date it last changed (YYYY-MM-DD). */
export interface LegalText {
  docs: Record<Lang, LegalDoc>;
  updated: string;
}
