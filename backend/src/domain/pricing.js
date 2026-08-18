import { round2, clampMoney } from './money.js';

/**
 * Server-authoritative pricing engine.
 * The client NEVER sends prices — totals are always recomputed here from
 * the current catalog snapshot loaded from the database.
 */

export const SHIPPING_METHODS = Object.freeze({
  standard: { code: 'standard', label: 'Standard Delivery (2-5 days)', fee: 60 },
  express: { code: 'express', label: 'Express Delivery (24-48h)', fee: 120 },
  pickup: { code: 'pickup', label: 'Store Pickup', fee: 0 },
});

/** Effective unit price of a product/variant considering discount price. */
export const effectiveUnitPrice = (product, variant = null) => {
  const base = variant?.price ?? product.price;
  const discount = variant?.discountPrice ?? product.discountPrice;
  if (discount != null && discount > 0 && discount < base) return round2(discount);
  return round2(base);
};

export const discountPercent = (price, compareAt) => {
  if (!compareAt || compareAt <= price) return 0;
  return Math.round(((compareAt - price) / compareAt) * 100);
};

/**
 * Compute cart/order totals.
 * @param {Array<{unitPrice:number, quantity:number}>} lines resolved line items
 * @param {object} opts
 * @param {number} [opts.couponDiscount] absolute discount from coupon engine
 * @param {number} [opts.shippingFee]
 * @param {number} [opts.taxRate] e.g. 0.14
 * @param {number} [opts.freeShippingThreshold]
 */
export const computeTotals = (lines, opts = {}) => {
  const {
    couponDiscount = 0,
    shippingFee = 0,
    taxRate = 0,
    freeShippingThreshold = Infinity,
  } = opts;

  const subtotal = round2(
    lines.reduce((sum, l) => sum + round2(l.unitPrice * l.quantity), 0)
  );
  const discount = clampMoney(Math.min(couponDiscount, subtotal));
  const taxableBase = clampMoney(subtotal - discount);
  const shipping = taxableBase >= freeShippingThreshold ? 0 : round2(shippingFee);
  const tax = round2(taxableBase * taxRate);
  const total = clampMoney(taxableBase + shipping + tax);

  return { subtotal, discount, shippingFee: shipping, tax, total, itemCount: lines.reduce((s, l) => s + l.quantity, 0) };
};

export default { SHIPPING_METHODS, effectiveUnitPrice, discountPercent, computeTotals };
