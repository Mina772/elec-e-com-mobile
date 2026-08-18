import mongoose from 'mongoose';

const bannerSchema = new mongoose.Schema(
  {
    title: { type: String, required: true, maxlength: 120 },
    subtitle: { type: String, maxlength: 200 },
    image: { type: String, required: true },
    ctaLabel: { type: String, default: 'Shop Now' },
    /** deep-link target: e.g. product:<slug>, category:<slug>, url:<https://...> */
    target: { type: String, default: null },
    placement: { type: String, enum: ['hero', 'promo', 'flash'], default: 'hero', index: true },
    sortOrder: { type: Number, default: 0 },
    startsAt: { type: Date, default: null },
    endsAt: { type: Date, default: null },
    isActive: { type: Boolean, default: true, index: true },
  },
  { timestamps: true }
);

export const Banner = mongoose.model('Banner', bannerSchema);
export default Banner;
