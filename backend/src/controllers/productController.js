import * as productService from '../services/productService.js';
import * as reviewService from '../services/reviewService.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok, created, paginated } from '../utils/apiResponse.js';

export const list = asyncHandler(async (req, res) => {
  const result = await productService.listProducts(req.query);
  return paginated(res, result);
});

export const get = asyncHandler(async (req, res) => {
  const product = await productService.getProduct(req.params.idOrSlug);
  const related = await productService.getRelatedProducts(product);
  return ok(res, { product, related });
});

export const suggestions = asyncHandler(async (req, res) => {
  const result = await productService.searchSuggestions(req.query.q);
  return ok(res, result);
});

export const reviews = asyncHandler(async (req, res) => {
  const product = await productService.getProduct(req.params.idOrSlug);
  const result = await reviewService.listProductReviews(product._id, req.query);
  return paginated(res, result);
});

// ---- Admin ----

export const adminList = asyncHandler(async (req, res) => {
  const result = await productService.listProducts(req.query, { includeInactive: true });
  return paginated(res, result);
});

export const adminCreate = asyncHandler(async (req, res) => {
  const product = await productService.createProduct(req.body);
  res.locals.auditResourceId = product._id.toString();
  return created(res, { product }, 'Product created');
});

export const adminUpdate = asyncHandler(async (req, res) => {
  const product = await productService.updateProduct(req.params.id, req.body);
  res.locals.auditResourceId = product._id.toString();
  return ok(res, { product }, 'Product updated');
});

export const adminDelete = asyncHandler(async (req, res) => {
  await productService.deleteProduct(req.params.id);
  res.locals.auditResourceId = req.params.id;
  return ok(res, {}, 'Product deleted');
});
