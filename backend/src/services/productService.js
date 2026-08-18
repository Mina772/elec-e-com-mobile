import { Product, Category, Brand } from '../models/index.js';
import ApiError from '../utils/ApiError.js';
import { parsePagination } from '../utils/pagination.js';

const SORTS = {
  relevance: { score: { $meta: 'textScore' } },
  newest: { createdAt: -1 },
  price_asc: { price: 1 },
  price_desc: { price: -1 },
  rating: { ratingAverage: -1, reviewCount: -1 },
  popularity: { soldCount: -1 },
  discount: { discountPrice: -1 },
};

/**
 * Build a MongoDB filter from validated query params.
 * All filtering happens in the database — never faked client-side.
 */
export const buildFilter = async (q, { includeInactive = false } = {}) => {
  const filter = { deletedAt: null };
  if (!includeInactive) filter.isActive = true;

  if (q.q) filter.$text = { $search: String(q.q) };
  if (q.sku) filter.sku = String(q.sku).toUpperCase();

  if (q.category) {
    const cat = await Category.findOne({ $or: [{ slug: q.category }, { _id: q.category.match(/^[a-f\d]{24}$/i) ? q.category : undefined }] }).catch(() => null);
    if (!cat) return null; // unknown category => empty result set
    const children = await Category.find({ parent: cat._id }).select('_id');
    filter.category = { $in: [cat._id, ...children.map((c) => c._id)] };
  }
  if (q.brand) {
    const brands = String(q.brand).split(',');
    const docs = await Brand.find({ $or: [{ slug: { $in: brands } }, { name: { $in: brands } }] }).select('_id');
    if (!docs.length) return null;
    filter.brand = { $in: docs.map((b) => b._id) };
  }
  if (q.minPrice != null || q.maxPrice != null) {
    filter.price = {};
    if (q.minPrice != null) filter.price.$gte = Number(q.minPrice);
    if (q.maxPrice != null) filter.price.$lte = Number(q.maxPrice);
  }
  if (q.minRating != null) filter.ratingAverage = { $gte: Number(q.minRating) };
  if (q.inStock === 'true' || q.inStock === true) filter.stock = { $gt: 0 };
  if (q.onSale === 'true' || q.onSale === true) filter.discountPrice = { $ne: null, $gt: 0 };
  if (q.featured === 'true' || q.featured === true) filter.isFeatured = true;
  if (q.flashDeal === 'true' || q.flashDeal === true) filter.isFlashDeal = true;

  // Specification filters (ram, storage, screen size, color, connectivity, os)
  const specFilters = [];
  const specMap = { ram: 'RAM', storage: 'Storage', screenSize: 'Screen Size', color: 'Color', connectivity: 'Connectivity', os: 'Operating System' };
  for (const [param, specKey] of Object.entries(specMap)) {
    if (q[param]) {
      const values = String(q[param]).split(',');
      specFilters.push({ specifications: { $elemMatch: { key: specKey, value: { $in: values.map((v) => new RegExp(`^${v.trim()}`, 'i')) } } } });
    }
  }
  if (specFilters.length) filter.$and = specFilters;

  return filter;
};

export const listProducts = async (query, opts = {}) => {
  const { page, limit, skip } = parsePagination(query, { defaultLimit: 20 });
  const filter = await buildFilter(query, opts);
  if (filter === null) return { items: [], page, limit, total: 0 };

  const sortKey = query.sort && SORTS[query.sort] ? query.sort : (query.q ? 'relevance' : 'newest');
  const sort = sortKey === 'relevance' && !query.q ? SORTS.newest : SORTS[sortKey];

  let find = Product.find(filter);
  if (filter.$text) find = find.select({ score: { $meta: 'textScore' } });

  const [items, total] = await Promise.all([
    find.sort(sort).skip(skip).limit(limit)
      .populate('brand', 'name slug logo')
      .populate('category', 'name slug')
      .lean({ virtuals: true }),
    Product.countDocuments(filter),
  ]);
  return { items, page, limit, total };
};

export const getProduct = async (idOrSlug, { includeInactive = false } = {}) => {
  const isId = /^[a-f\d]{24}$/i.test(idOrSlug);
  const filter = isId ? { _id: idOrSlug } : { slug: idOrSlug };
  if (!includeInactive) { filter.isActive = true; filter.deletedAt = null; }
  const product = await Product.findOne(filter)
    .populate('brand', 'name slug logo')
    .populate('category', 'name slug parent');
  if (!product) throw ApiError.notFound('Product not found');
  return product;
};

export const getRelatedProducts = async (product, limit = 8) => {
  return Product.find({
    _id: { $ne: product._id },
    isActive: true,
    deletedAt: null,
    $or: [{ category: product.category }, { brand: product.brand }],
  })
    .sort({ soldCount: -1 })
    .limit(limit)
    .populate('brand', 'name slug logo')
    .lean({ virtuals: true });
};

export const searchSuggestions = async (q, limit = 8) => {
  if (!q || q.length < 2) return [];
  const re = new RegExp(q.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');
  const [products, brands, categories] = await Promise.all([
    Product.find({ isActive: true, deletedAt: null, $or: [{ name: re }, { sku: re }] })
      .select('name slug sku images price discountPrice').limit(limit).lean(),
    Brand.find({ isActive: true, name: re }).select('name slug logo').limit(3).lean(),
    Category.find({ isActive: true, name: re }).select('name slug').limit(3).lean(),
  ]);
  return { products, brands, categories };
};

export const createProduct = async (data) => {
  const [brand, category] = await Promise.all([
    Brand.findById(data.brand),
    Category.findById(data.category),
  ]);
  if (!brand) throw ApiError.badRequest('Unknown brand');
  if (!category) throw ApiError.badRequest('Unknown category');
  return Product.create(data);
};

export const updateProduct = async (id, data) => {
  const product = await Product.findById(id);
  if (!product || product.deletedAt) throw ApiError.notFound('Product not found');
  const immutable = ['_id', 'ratingAverage', 'reviewCount', 'soldCount', 'createdAt'];
  for (const [k, v] of Object.entries(data)) {
    if (!immutable.includes(k)) product[k] = v;
  }
  await product.save();
  return product;
};

export const deleteProduct = async (id) => {
  const product = await Product.findById(id);
  if (!product || product.deletedAt) throw ApiError.notFound('Product not found');
  product.deletedAt = new Date();
  product.isActive = false;
  await product.save();
};

export default {
  buildFilter, listProducts, getProduct, getRelatedProducts,
  searchSuggestions, createProduct, updateProduct, deleteProduct,
};
