import { Cart, Product, Coupon, CouponRedemption } from '../models/index.js';
import ApiError from '../utils/ApiError.js';
import { effectiveUnitPrice, computeTotals, SHIPPING_METHODS } from '../domain/pricing.js';
import { evaluateCoupon, CouponError } from '../domain/couponRules.js';
import { env } from '../config/env.js';

const getOrCreateCart = async (userId) => {
  let cart = await Cart.findOne({ user: userId });
  if (!cart) cart = await Cart.create({ user: userId, items: [] });
  return cart;
};

const findVariant = (product, variantSku) =>
  (product.variants || []).find((v) => v.sku === variantSku && v.isActive);

/**
 * Resolve cart items against the live catalog. Handles every edge case:
 * deleted products, deactivated products, price changes, stock shortages.
 * Prices are ALWAYS taken from the database — never from the client.
 */
export const resolveCart = async (cart, { shippingMethod = 'standard', userId = null } = {}) => {
  const lines = [];
  const issues = [];

  for (const item of cart.items) {
    const product = await Product.findById(item.product).lean({ virtuals: true });
    if (!product || product.deletedAt || !product.isActive) {
      issues.push({ productId: String(item.product), code: 'UNAVAILABLE', message: 'Product is no longer available' });
      continue;
    }
    let variant = null;
    if (item.variantSku) {
      variant = findVariant(product, item.variantSku);
      if (!variant) {
        issues.push({ productId: String(product._id), variantSku: item.variantSku, code: 'VARIANT_UNAVAILABLE', message: 'Selected variant is no longer available' });
        continue;
      }
    }
    const available = variant ? variant.stock : product.stock;
    let quantity = item.quantity;
    if (available <= 0) {
      issues.push({ productId: String(product._id), variantSku: item.variantSku || null, code: 'OUT_OF_STOCK', message: `"${product.name}" is out of stock` });
      continue;
    }
    if (available < quantity) {
      issues.push({ productId: String(product._id), variantSku: item.variantSku || null, code: 'PARTIAL_STOCK', message: `Only ${available} left of "${product.name}"`, available });
      quantity = available;
    }
    const unitPrice = effectiveUnitPrice(product, variant);
    lines.push({
      productId: product._id,
      variantSku: item.variantSku || null,
      variantLabel: variant ? [variant.color, variant.storage, variant.ram].filter(Boolean).join(' / ') || variant.name : null,
      name: product.name,
      sku: variant ? variant.sku : product.sku,
      image: product.images?.find((i) => i.isPrimary)?.url || product.images?.[0]?.url || null,
      slug: product.slug,
      unitPrice,
      quantity,
      lineTotal: Math.round(unitPrice * quantity * 100) / 100,
      available,
    });
  }

  // Coupon
  let couponDiscount = 0;
  let couponInfo = null;
  let couponIssue = null;
  const subtotalOnly = computeTotals(lines).subtotal;
  if (cart.couponCode) {
    const coupon = await Coupon.findOne({ code: cart.couponCode }).lean();
    try {
      const userUses = userId && coupon
        ? await CouponRedemption.countDocuments({ coupon: coupon._id, user: userId })
        : 0;
      const { discount } = evaluateCoupon(coupon, {
        subtotal: subtotalOnly,
        totalUses: coupon?.usedCount || 0,
        userUses,
      });
      couponDiscount = discount;
      couponInfo = { code: coupon.code, type: coupon.type, value: coupon.value, discount };
    } catch (err) {
      if (err instanceof CouponError) {
        couponIssue = { code: err.code, message: err.message };
      } else throw err;
    }
  }

  const method = SHIPPING_METHODS[shippingMethod] || SHIPPING_METHODS.standard;
  const totals = computeTotals(lines, {
    couponDiscount,
    shippingFee: method.fee,
    taxRate: env.taxRate,
    freeShippingThreshold: env.freeShippingThreshold,
  });

  return { lines, totals, coupon: couponInfo, couponIssue, issues, shippingMethod: method.code, currency: env.currency };
};

export const getCart = async (userId, opts = {}) => {
  const cart = await getOrCreateCart(userId);
  const resolved = await resolveCart(cart, { ...opts, userId });
  return { cartId: cart._id, couponCode: cart.couponCode, ...resolved };
};

export const addItem = async (userId, { productId, variantSku = null, quantity = 1 }) => {
  const product = await Product.findOne({ _id: productId, isActive: true, deletedAt: null });
  if (!product) throw ApiError.notFound('Product not found');
  let available = product.stock;
  if (variantSku) {
    const variant = findVariant(product, variantSku);
    if (!variant) throw ApiError.badRequest('Selected variant is not available');
    available = variant.stock;
  }
  if (available <= 0) throw ApiError.conflict('Product is out of stock');

  const cart = await getOrCreateCart(userId);
  const existing = cart.items.find(
    (i) => i.product.toString() === productId && (i.variantSku || null) === (variantSku || null)
  );
  const newQty = Math.min((existing?.quantity || 0) + quantity, available, 99);
  if (existing) existing.quantity = newQty;
  else cart.items.push({ product: productId, variantSku, quantity: Math.min(quantity, available, 99) });
  await cart.save();
  return getCart(userId);
};

export const updateItemQuantity = async (userId, { productId, variantSku = null, quantity }) => {
  const cart = await getOrCreateCart(userId);
  const item = cart.items.find(
    (i) => i.product.toString() === productId && (i.variantSku || null) === (variantSku || null)
  );
  if (!item) throw ApiError.notFound('Item not in cart');
  if (quantity <= 0) {
    cart.items = cart.items.filter((i) => i !== item);
  } else {
    item.quantity = Math.min(quantity, 99);
  }
  await cart.save();
  return getCart(userId);
};

export const removeItem = async (userId, { productId, variantSku = null }) => {
  const cart = await getOrCreateCart(userId);
  cart.items = cart.items.filter(
    (i) => !(i.product.toString() === productId && (i.variantSku || null) === (variantSku || null))
  );
  await cart.save();
  return getCart(userId);
};

export const clearCart = async (userId) => {
  const cart = await getOrCreateCart(userId);
  cart.items = [];
  cart.couponCode = null;
  await cart.save();
  return getCart(userId);
};

export const applyCoupon = async (userId, code) => {
  const coupon = await Coupon.findOne({ code: code.toUpperCase() }).lean();
  if (!coupon) throw ApiError.badRequest('Invalid coupon code');
  const cart = await getOrCreateCart(userId);
  cart.couponCode = code.toUpperCase();
  await cart.save();
  const result = await getCart(userId);
  if (result.couponIssue) {
    // Roll back invalid coupon so it doesn't linger on the cart.
    cart.couponCode = null;
    await cart.save();
    throw ApiError.badRequest(result.couponIssue.message, [result.couponIssue]);
  }
  return result;
};

export const removeCoupon = async (userId) => {
  const cart = await getOrCreateCart(userId);
  cart.couponCode = null;
  await cart.save();
  return getCart(userId);
};

export default {
  resolveCart, getCart, addItem, updateItemQuantity, removeItem, clearCart, applyCoupon, removeCoupon,
};
