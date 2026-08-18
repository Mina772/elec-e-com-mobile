import * as cartService from '../services/cartService.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok } from '../utils/apiResponse.js';

export const getCart = asyncHandler(async (req, res) =>
  ok(res, await cartService.getCart(req.user._id, { shippingMethod: req.query.shippingMethod })));

export const addItem = asyncHandler(async (req, res) =>
  ok(res, await cartService.addItem(req.user._id, req.body), 'Item added to cart'));

export const updateItem = asyncHandler(async (req, res) =>
  ok(res, await cartService.updateItemQuantity(req.user._id, req.body), 'Cart updated'));

export const removeItem = asyncHandler(async (req, res) =>
  ok(res, await cartService.removeItem(req.user._id, {
    productId: req.params.productId,
    variantSku: req.query.variantSku || null,
  }), 'Item removed'));

export const clear = asyncHandler(async (req, res) =>
  ok(res, await cartService.clearCart(req.user._id), 'Cart cleared'));

export const applyCoupon = asyncHandler(async (req, res) =>
  ok(res, await cartService.applyCoupon(req.user._id, req.body.code), 'Coupon applied'));

export const removeCoupon = asyncHandler(async (req, res) =>
  ok(res, await cartService.removeCoupon(req.user._id), 'Coupon removed'));
