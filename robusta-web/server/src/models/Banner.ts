import { Schema, model, type InferSchemaType } from 'mongoose';

/**
 * A picture in the customer app's home-screen banner row (docs/banners.md).
 * Image only: any wording is drawn into the picture itself, which is why a
 * banner may carry one picture per language.
 */
const bannerSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    /** The picture shown when there is none for the reader's language. */
    image: { type: String, required: true },
    images: {
      uz: { type: String, default: '' },
      ru: { type: String, default: '' },
      en: { type: String, default: '' },
    },
    /** Read out by screen readers; never drawn on screen. */
    alt: { type: String, default: '' },
    active: { type: Boolean, default: true },
    startsAt: { type: Date, default: null },
    endsAt: { type: Date, default: null },
    /** Empty means every branch. */
    branchIds: { type: [String], default: [] },
    sort: { type: Number, required: true, default: 0 },
    createdAt: { type: Date, default: () => new Date() },
    updatedAt: { type: Date, default: () => new Date() },
    createdBy: { type: String, default: '' },
    updatedBy: { type: String, default: '' },
  },
  { versionKey: false }
);

bannerSchema.index({ active: 1, sort: 1 });

export type BannerDoc = InferSchemaType<typeof bannerSchema>;

export const Banner = model('Banner', bannerSchema);

export const BANNER_LANGS = ['uz', 'ru', 'en'] as const;
export type BannerLang = (typeof BANNER_LANGS)[number];

/** At most this many switched on at once — more slides than this is noise. */
export const MAX_ACTIVE_BANNERS = 10;
/** All banners, switched off ones included. Keeps the owner's list unpaged. */
export const MAX_BANNERS = 50;
export const MIN_WIDTH = 1000;
export const MIN_HEIGHT = 500;
export const MAX_ALT = 150;
