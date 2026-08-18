import { test, describe } from 'node:test';
import assert from 'node:assert/strict';
import { PAYMENT_STATUS, resolveCallback, canTransition } from '../../src/domain/paymentStateMachine.js';

describe('payment state machine', () => {
  test('pending → paid applies', () => {
    assert.equal(resolveCallback(PAYMENT_STATUS.PENDING, PAYMENT_STATUS.PAID), 'apply');
    assert.equal(resolveCallback(PAYMENT_STATUS.PROCESSING, PAYMENT_STATUS.PAID), 'apply');
  });

  test('duplicate success callback is ignored (idempotent)', () => {
    assert.equal(resolveCallback(PAYMENT_STATUS.PAID, PAYMENT_STATUS.PAID), 'ignore_duplicate');
  });

  test('late failure callback after success cannot downgrade', () => {
    assert.equal(resolveCallback(PAYMENT_STATUS.PAID, PAYMENT_STATUS.FAILED), 'ignore_duplicate');
    assert.equal(resolveCallback(PAYMENT_STATUS.PAID, PAYMENT_STATUS.CANCELLED), 'ignore_duplicate');
  });

  test('failed payment can be retried and later succeed (delayed callback)', () => {
    assert.equal(resolveCallback(PAYMENT_STATUS.FAILED, PAYMENT_STATUS.PROCESSING), 'apply');
    assert.equal(resolveCallback(PAYMENT_STATUS.FAILED, PAYMENT_STATUS.PAID), 'apply');
  });

  test('cancelled payment can be retried', () => {
    assert.equal(resolveCallback(PAYMENT_STATUS.CANCELLED, PAYMENT_STATUS.PROCESSING), 'apply');
  });

  test('refund only from paid', () => {
    assert.ok(canTransition(PAYMENT_STATUS.PAID, PAYMENT_STATUS.REFUNDED));
    assert.equal(canTransition(PAYMENT_STATUS.PENDING, PAYMENT_STATUS.REFUNDED), false);
  });
});
