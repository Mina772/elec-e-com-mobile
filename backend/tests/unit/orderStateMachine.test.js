import { test, describe } from 'node:test';
import assert from 'node:assert/strict';
import {
  ORDER_STATUS, canTransition, assertTransition, isCustomerCancellable, releasesStock,
} from '../../src/domain/orderStateMachine.js';

describe('order state machine', () => {
  test('happy path transitions', () => {
    const path = [
      ORDER_STATUS.PENDING, ORDER_STATUS.CONFIRMED, ORDER_STATUS.PROCESSING,
      ORDER_STATUS.PACKED, ORDER_STATUS.SHIPPED, ORDER_STATUS.OUT_FOR_DELIVERY,
      ORDER_STATUS.DELIVERED,
    ];
    for (let i = 0; i < path.length - 1; i += 1) {
      assert.ok(canTransition(path[i], path[i + 1]), `${path[i]} → ${path[i + 1]}`);
    }
  });

  test('illegal transitions are rejected', () => {
    assert.equal(canTransition(ORDER_STATUS.PENDING, ORDER_STATUS.DELIVERED), false);
    assert.equal(canTransition(ORDER_STATUS.DELIVERED, ORDER_STATUS.PENDING), false);
    assert.equal(canTransition(ORDER_STATUS.CANCELLED, ORDER_STATUS.CONFIRMED), false);
    assert.equal(canTransition(ORDER_STATUS.SHIPPED, ORDER_STATUS.CANCELLED), false);
    assert.throws(() => assertTransition(ORDER_STATUS.DELIVERED, ORDER_STATUS.SHIPPED));
  });

  test('delivered orders can be returned', () => {
    assert.ok(canTransition(ORDER_STATUS.DELIVERED, ORDER_STATUS.RETURNED));
  });

  test('customer cancellation window', () => {
    assert.ok(isCustomerCancellable(ORDER_STATUS.PENDING));
    assert.ok(isCustomerCancellable(ORDER_STATUS.CONFIRMED));
    assert.ok(isCustomerCancellable(ORDER_STATUS.PROCESSING));
    assert.equal(isCustomerCancellable(ORDER_STATUS.SHIPPED), false);
    assert.equal(isCustomerCancellable(ORDER_STATUS.DELIVERED), false);
  });

  test('stock release triggers', () => {
    assert.ok(releasesStock(ORDER_STATUS.CANCELLED));
    assert.ok(releasesStock(ORDER_STATUS.RETURNED));
    assert.equal(releasesStock(ORDER_STATUS.DELIVERED), false);
  });
});
