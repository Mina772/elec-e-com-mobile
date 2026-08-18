import { test, describe } from 'node:test';
import assert from 'node:assert/strict';
import { evaluateCoupon, CouponError } from '../../src/domain/couponRules.js';

const base = {
  code: 'TEST', isActive: true, type: 'percentage', value: 10,
  minOrderAmount: null, maxDiscount: null, usageLimit: null, perUserLimit: null,
  startsAt: null, expiresAt: null,
};

const throwsCode = (fn, code) => {
  try {
    fn();
    assert.fail('expected CouponError');
  } catch (err) {
    assert.ok(err instanceof CouponError, `expected CouponError, got ${err}`);
    assert.equal(err.code, code);
  }
};

describe('coupon rules', () => {
  test('percentage discount', () => {
    const { discount } = evaluateCoupon(base, { subtotal: 1000 });
    assert.equal(discount, 100);
  });

  test('percentage respects maxDiscount cap', () => {
    const { discount } = evaluateCoupon({ ...base, value: 50, maxDiscount: 200 }, { subtotal: 1000 });
    assert.equal(discount, 200);
  });

  test('fixed discount cannot exceed subtotal', () => {
    const { discount } = evaluateCoupon({ ...base, type: 'fixed', value: 500 }, { subtotal: 300 });
    assert.equal(discount, 300);
  });

  test('missing coupon', () => throwsCode(() => evaluateCoupon(null, { subtotal: 100 }), 'COUPON_INVALID'));

  test('inactive coupon', () =>
    throwsCode(() => evaluateCoupon({ ...base, isActive: false }, { subtotal: 100 }), 'COUPON_INACTIVE'));

  test('expired coupon', () =>
    throwsCode(() => evaluateCoupon({ ...base, expiresAt: new Date(Date.now() - 1000) }, { subtotal: 100 }), 'COUPON_EXPIRED'));

  test('not started coupon', () =>
    throwsCode(() => evaluateCoupon({ ...base, startsAt: new Date(Date.now() + 1000) }, { subtotal: 100 }), 'COUPON_NOT_STARTED'));

  test('global usage limit reached', () =>
    throwsCode(() => evaluateCoupon({ ...base, usageLimit: 5 }, { subtotal: 100, totalUses: 5 }), 'COUPON_EXHAUSTED'));

  test('per-user limit reached', () =>
    throwsCode(() => evaluateCoupon({ ...base, perUserLimit: 1 }, { subtotal: 100, userUses: 1 }), 'COUPON_USER_LIMIT'));

  test('minimum order enforced', () =>
    throwsCode(() => evaluateCoupon({ ...base, minOrderAmount: 1000 }, { subtotal: 500 }), 'COUPON_MIN_ORDER'));

  test('boundary: subtotal exactly at minimum passes', () => {
    const { discount } = evaluateCoupon({ ...base, minOrderAmount: 1000 }, { subtotal: 1000 });
    assert.equal(discount, 100);
  });
});
