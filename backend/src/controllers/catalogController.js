import { Category, Brand, Banner } from '../models/index.js';
import ApiError from '../utils/ApiError.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok, created } from '../utils/apiResponse.js';

// ---- Categories ----

export const listCategories = asyncHandler(async (req, res) => {
  const filter = req.query.all === 'true' && req.user && req.user.role !== 'customer' ? {} : { isActive: true };
  const categories = await Category.find(filter).sort({ sortOrder: 1, name: 1 }).lean();
  return ok(res, { categories });
});

export const createCategory = asyncHandler(async (req, res) => {
  const category = await Category.create(req.body);
  res.locals.auditResourceId = category._id.toString();
  return created(res, { category }, 'Category created');
});

export const updateCategory = asyncHandler(async (req, res) => {
  const category = await Category.findByIdAndUpdate(req.params.id, req.body, { new: true, runValidators: true });
  if (!category) throw ApiError.notFound('Category not found');
  res.locals.auditResourceId = category._id.toString();
  return ok(res, { category }, 'Category updated');
});

export const deleteCategory = asyncHandler(async (req, res) => {
  const category = await Category.findByIdAndDelete(req.params.id);
  if (!category) throw ApiError.notFound('Category not found');
  await Category.updateMany({ parent: category._id }, { $set: { parent: null } });
  res.locals.auditResourceId = req.params.id;
  return ok(res, {}, 'Category deleted');
});

// ---- Brands ----

export const listBrands = asyncHandler(async (req, res) => {
  const filter = req.query.all === 'true' && req.user && req.user.role !== 'customer' ? {} : { isActive: true };
  const brands = await Brand.find(filter).sort({ sortOrder: 1, name: 1 }).lean();
  return ok(res, { brands });
});

export const createBrand = asyncHandler(async (req, res) => {
  const brand = await Brand.create(req.body);
  res.locals.auditResourceId = brand._id.toString();
  return created(res, { brand }, 'Brand created');
});

export const updateBrand = asyncHandler(async (req, res) => {
  const brand = await Brand.findByIdAndUpdate(req.params.id, req.body, { new: true, runValidators: true });
  if (!brand) throw ApiError.notFound('Brand not found');
  return ok(res, { brand }, 'Brand updated');
});

export const deleteBrand = asyncHandler(async (req, res) => {
  const brand = await Brand.findByIdAndDelete(req.params.id);
  if (!brand) throw ApiError.notFound('Brand not found');
  return ok(res, {}, 'Brand deleted');
});

// ---- Banners ----

export const listBanners = asyncHandler(async (req, res) => {
  const now = new Date();
  const filter = {
    isActive: true,
    $and: [
      { $or: [{ startsAt: null }, { startsAt: { $lte: now } }] },
      { $or: [{ endsAt: null }, { endsAt: { $gte: now } }] },
    ],
  };
  if (req.query.placement) filter.placement = req.query.placement;
  const banners = await Banner.find(filter).sort({ sortOrder: 1 }).lean();
  return ok(res, { banners });
});

export const adminListBanners = asyncHandler(async (_req, res) => {
  const banners = await Banner.find().sort({ placement: 1, sortOrder: 1 }).lean();
  return ok(res, { banners });
});

export const createBanner = asyncHandler(async (req, res) => {
  const banner = await Banner.create(req.body);
  return created(res, { banner }, 'Banner created');
});

export const updateBanner = asyncHandler(async (req, res) => {
  const banner = await Banner.findByIdAndUpdate(req.params.id, req.body, { new: true, runValidators: true });
  if (!banner) throw ApiError.notFound('Banner not found');
  return ok(res, { banner }, 'Banner updated');
});

export const deleteBanner = asyncHandler(async (req, res) => {
  const banner = await Banner.findByIdAndDelete(req.params.id);
  if (!banner) throw ApiError.notFound('Banner not found');
  return ok(res, {}, 'Banner deleted');
});
