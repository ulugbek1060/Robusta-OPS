/** A home-screen banner in the customer app (docs/banners.md). Image only. */
export const BANNER_LANGS = ['uz', 'ru', 'en'] as const;
export type BannerLang = (typeof BANNER_LANGS)[number];

/** Worked out on the server, by the same rule the app list filters with. */
export type BannerState = 'active' | 'off' | 'scheduled' | 'expired' | 'nowhere';

export interface Banner {
  id: string;
  /** `/uploads/...`, shown when there is none for the reader's language. */
  image: string;
  images: Record<BannerLang, string>;
  /** For screen readers only. */
  alt: string;
  active: boolean;
  startsAt: string | null;
  endsAt: string | null;
  /** Empty = every branch. */
  branchIds: string[];
  sort: number;
  state: BannerState;
  createdAt: string;
  updatedAt: string;
}

export interface BannerList {
  docs: Banner[];
  maxActive: number;
  max: number;
  minWidth: number;
  minHeight: number;
}

export interface BannerFields {
  active?: boolean;
  startsAt?: string | null;
  endsAt?: string | null;
  branchIds?: string[];
  alt?: string;
}

/** The banner picture's shape in the app: twice as wide as tall. */
export const BANNER_RATIO = 2;
export const MAX_ALT = 150;
