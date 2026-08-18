import { round2 } from './money.js';

/**
 * Pure coupon validation & discount calculation.
 * Persistence-level checks (usage counters, per-user counts) are passed in
 * so this stays deterministic and unit-testable.
 */

export const COUPON_TYPES = Object.freeze({ PERCENTAGE: 'percentage', FIXED: 'fixed' });

export class CouponError extends Error {
  constructor(code, message) {
    super(message);
    this.code = code;
  }
}

/**
 * @param {object} coupon coupon document (plain object)
 * @param {object} ctx { subtotal, now, totalUses, userUses }
 * @returns {{discount:number}} absolute discount amount
 * @throws {CouponError}
 */
export const evaluateCoupon = (coupon, ctx) => {
  const now = ctx.now ?? new Date();
  const { subtotal, totalUses = 0, userUses = 0 } = ctx;

  if (!coupon) throw new CouponError('COUPON_INVALID', 'Invalid coupon code');
  if (!coupon.isActive) throw new CouponError('COUPON_INACTIVE', 'This coupon is no longer active');
  if (coupon.startsAt && now < new Date(coupon.startsAt)) {
    throw new CouponError('COUPON_NOT_STARTED', 'This coupon is not active yet');
  }
  if (coupon.expiresAt && now > new Date(coupon.expiresAt)) {
    throw new CouponError('COUPON_EXPIRED', 'This coupon has expired');
  }
  if (coupon.usageLimit != null && totalUses >= coupon.usageLimit) {
    throw new CouponError('COUPON_EXHAUSTED', 'This coupon has reached its usage limit');
  }
  if (coupon.perUserLimit != null && userUses >= coupon.perUserLimit) {
    throw new CouponError('COUPON_USER_LIMIT', 'You have already used this coupon the maximum number of times');
  }
  if (coupon.minOrderAmount != null && subtotal < coupon.minOrderAmount) {
    throw new CouponError(
      'COUPON_MIN_ORDER',
      `A minimum order of ${coupon.minOrderAmount} is required for this coupon`
    );
  }

  let discount;
  if (coupon.type === COUPON_TYPES.PERCENTAGE) {
    discount = round2(subtotal * (coupon.value / 100));
    if (coupon.maxDiscount != null) discount = Math.min(discount, coupon.maxDiscount);
  } else if (coupon.type === COUPON_TYPES.FIXED) {
    discount = Math.min(round2(coupon.value), subtotal);
  } else {
    throw new CouponError('COUPON_INVALID', 'Unsupported coupon type');
  }

  return { discount: round2(Math.max(0, Math.min(discount, subtotal))) };
};

export default { COUPON_TYPES, CouponError, evaluateCoupon };
