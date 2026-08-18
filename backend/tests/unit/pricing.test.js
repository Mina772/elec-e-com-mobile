import { test, describe } from 'node:test';
import assert from 'node:assert/strict';
import { computeTotals, effectiveUnitPrice, discountPercent, SHIPPING_METHODS } from '../../src/domain/pricing.js';
import { round2, toCents, fromCents } from '../../src/domain/money.js';

describe('money', () => {
  test('round2 avoids floating point drift', () => {
    assert.equal(round2(0.1 + 0.2), 0.3);
    assert.equal(round2(1234.005), 1234.01);
  });
  test('cents conversion round-trips', () => {
    assert.equal(toCents(89999.99), 8999999);
    assert.equal(fromCents(8999999), 89999.99);
  });
});

describe('pricing', () => {
  test('effectiveUnitPrice prefers valid discount price', () => {
    assert.equal(effectiveUnitPrice({ price: 100, discountPrice: 80 }), 80);
    assert.equal(effectiveUnitPrice({ price: 100, discountPrice: null }), 100);
    assert.equal(effectiveUnitPrice({ price: 100, discountPrice: 120 }), 100); // invalid discount ignored
    assert.equal(effectiveUnitPrice({ price: 100, discountPrice: 0 }), 100);
  });

  test('variant price overrides product price', () => {
    assert.equal(effectiveUnitPrice({ price: 100 }, { price: 150 }), 150);
    assert.equal(effectiveUnitPrice({ price: 100, discountPrice: 90 }, { price: 150, discountPrice: 140 }), 140);
  });

  test('discountPercent', () => {
    assert.equal(discountPercent(80, 100), 20);
    assert.equal(discountPercent(100, 100), 0);
    assert.equal(discountPercent(100, null), 0);
  });

  test('computeTotals sums lines with tax and shipping', () => {
    const totals = computeTotals(
      [{ unitPrice: 100, quantity: 2 }, { unitPrice: 50, quantity: 1 }],
      { shippingFee: 60, taxRate: 0.14 }
    );
    assert.equal(totals.subtotal, 250);
    assert.equal(totals.shippingFee, 60);
    assert.equal(totals.tax, 35);
    assert.equal(totals.total, 345);
    assert.equal(totals.itemCount, 3);
  });

  test('discount is capped at subtotal and reduces the tax base', () => {
    const totals = computeTotals([{ unitPrice: 100, quantity: 1 }], {
      couponDiscount: 500, taxRate: 0.10, shippingFee: 0,
    });
    assert.equal(totals.discount, 100);
    assert.equal(totals.tax, 0);
    assert.equal(totals.total, 0);
  });

  test('free shipping threshold applies after discount', () => {
    const below = computeTotals([{ unitPrice: 4000, quantity: 1 }], {
      shippingFee: 60, freeShippingThreshold: 5000,
    });
    assert.equal(below.shippingFee, 60);
    const above = computeTotals([{ unitPrice: 6000, quantity: 1 }], {
      shippingFee: 60, freeShippingThreshold: 5000,
    });
    assert.equal(above.shippingFee, 0);
    const discountedBelow = computeTotals([{ unitPrice: 5200, quantity: 1 }], {
      couponDiscount: 500, shippingFee: 60, freeShippingThreshold: 5000,
    });
    assert.equal(discountedBelow.shippingFee, 60);
  });

  test('shipping methods are defined', () => {
    assert.ok(SHIPPING_METHODS.standard.fee >= 0);
    assert.equal(SHIPPING_METHODS.pickup.fee, 0);
  });
});
