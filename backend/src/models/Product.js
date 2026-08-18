import mongoose from 'mongoose';
import slugify from '../utils/slugify.js';

const imageSchema = new mongoose.Schema(
  {
    url: { type: String, required: true },
    thumbnailUrl: { type: String },
    alt: { type: String, default: '' },
    isPrimary: { type: Boolean, default: false },
    sortOrder: { type: Number, default: 0 },
  },
  { _id: false }
);

const variantSchema = new mongoose.Schema({
  sku: { type: String, required: true, trim: true, uppercase: true },
  name: { type: String, trim: true },
  color: { type: String, trim: true },
  colorHex: { type: String, trim: true },
  storage: { type: String, trim: true },
  ram: { type: String, trim: true },
  price: { type: Number, min: 0 },
  discountPrice: { type: Number, min: 0, default: null },
  stock: { type: Number, min: 0, default: 0 },
  isActive: { type: Boolean, default: true },
});

const specSchema = new mongoose.Schema(
  {
    group: { type: String, trim: true, default: 'General' },
    key: { type: String, required: true, trim: true },
    value: { type: String, required: true, trim: true },
  },
  { _id: false }
);

const productSchema = new mongoose.Schema(
  {
    name: { type: String, required: true, trim: true, maxlength: 200 },
    slug: { type: String, unique: true, index: true },
    sku: { type: String, required: true, unique: true, uppercase: true, trim: true },
    brand: { type: mongoose.Schema.Types.ObjectId, ref: 'Brand', required: true, index: true },
    category: { type: mongoose.Schema.Types.ObjectId, ref: 'Category', required: true, index: true },
    description: { type: String, required: true, maxlength: 10000 },
    shortDescription: { type: String, maxlength: 500 },
    specifications: [specSchema],
    price: { type: Number, required: true, min: 0 },
    compareAtPrice: { type: Number, min: 0, default: null },
    discountPrice: { type: Number, min: 0, default: null },
    currency: { type: String, default: 'EGP' },
    stock: { type: Number, min: 0, default: 0 },
    lowStockThreshold: { type: Number, min: 0, default: 5 },
    images: [imageSchema],
    variants: [variantSchema],
    warrantyMonths: { type: Number, default: 12 },
    ratingAverage: { type: Number, min: 0, max: 5, default: 0, set: (v) => Math.round(v * 10) / 10 },
    reviewCount: { type: Number, default: 0 },
    soldCount: { type: Number, default: 0, index: true },
    isFeatured: { type: Boolean, default: false, index: true },
    isFlashDeal: { type: Boolean, default: false, index: true },
    flashDealEndsAt: { type: Date, default: null },
    isActive: { type: Boolean, default: true, index: true },
    seo: {
      title: String,
      description: String,
      keywords: [String],
    },
    deletedAt: { type: Date, default: null },
  },
  { timestamps: true, toJSON: { virtuals: true }, toObject: { virtuals: true } }
);

productSchema.virtual('effectivePrice').get(function effectivePrice() {
  if (this.discountPrice != null && this.discountPrice > 0 && this.discountPrice < this.price) {
    return this.discountPrice;
  }
  return this.price;
});

productSchema.virtual('discountPercent').get(function discountPercent() {
  const base = this.compareAtPrice && this.compareAtPrice > this.price ? this.compareAtPrice : this.price;
  const eff = this.effectivePrice;
  if (!base || base <= eff) return 0;
  return Math.round(((base - eff) / base) * 100);
});

productSchema.virtual('inStock').get(function inStock() {
  return this.stock > 0 || (this.variants || []).some((v) => v.stock > 0);
});

productSchema.pre('validate', function preValidate(next) {
  if (!this.slug && this.name) this.slug = `${slugify(this.name)}-${this.sku?.toLowerCase() || ''}`.replace(/-$/, '');
  next();
});

// Search & common filter indexes
productSchema.index({ name: 'text', description: 'text', shortDescription: 'text', 'seo.keywords': 'text' },
  { weights: { name: 10, shortDescription: 5, description: 1 } });
productSchema.index({ price: 1, isActive: 1 });
productSchema.index({ ratingAverage: -1 });
productSchema.index({ createdAt: -1 });
productSchema.index({ category: 1, brand: 1, isActive: 1 });

export const Product = mongoose.model('Product', productSchema);
export default Product;
