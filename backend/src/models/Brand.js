import mongoose from 'mongoose';
import slugify from '../utils/slugify.js';

const brandSchema = new mongoose.Schema(
  {
    name: { type: String, required: true, trim: true, unique: true, maxlength: 100 },
    slug: { type: String, unique: true, index: true },
    logo: { type: String },
    description: { type: String, maxlength: 1000 },
    isActive: { type: Boolean, default: true, index: true },
    sortOrder: { type: Number, default: 0 },
  },
  { timestamps: true }
);

brandSchema.pre('validate', function preValidate(next) {
  if (!this.slug && this.name) this.slug = slugify(this.name);
  next();
});

export const Brand = mongoose.model('Brand', brandSchema);
export default Brand;
