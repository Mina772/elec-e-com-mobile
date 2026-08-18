import { Wishlist, Product } from '../models/index.js';
import * as cartService from '../services/cartService.js';
import ApiError from '../utils/ApiError.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok } from '../utils/apiResponse.js';

const getOrCreate = async (userId) =>
  (await Wishlist.findOne({ user: userId })) || (await Wishlist.create({ user: userId, products: [] }));

export const getWishlist = asyncHandler(async (req, res) => {
  const wishlist = await getOrCreate(req.user._id);
  const products = await Product.find({ _id: { $in: wishlist.products }, deletedAt: null })
    .populate('brand', 'name slug logo')
    .lean({ virtuals: true });
  return ok(res, { products });
});

export const addProduct = asyncHandler(async (req, res) => {
  const product = await Product.findOne({ _id: req.body.productId, isActive: true, deletedAt: null });
  if (!product) throw ApiError.notFound('Product not found');
  await Wishlist.updateOne(
    { user: req.user._id },
    { $addToSet: { products: product._id } },
    { upsert: true }
  );
  return ok(res, {}, 'Added to wishlist');
});

export const removeProduct = asyncHandler(async (req, res) => {
  await Wishlist.updateOne({ user: req.user._id }, { $pull: { products: req.params.productId } });
  return ok(res, {}, 'Removed from wishlist');
});

export const moveToCart = asyncHandler(async (req, res) => {
  const result = await cartService.addItem(req.user._id, {
    productId: req.params.productId,
    variantSku: req.body?.variantSku || null,
    quantity: 1,
  });
  await Wishlist.updateOne({ user: req.user._id }, { $pull: { products: req.params.productId } });
  return ok(res, result, 'Moved to cart');
});
