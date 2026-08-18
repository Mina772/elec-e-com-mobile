/**
 * Order lifecycle state machine — the single source of truth for allowed
 * transitions. Enforced server-side on every status change (customer
 * cancellation and admin updates alike).
 */

export const ORDER_STATUS = Object.freeze({
  PENDING: 'pending',
  CONFIRMED: 'confirmed',
  PROCESSING: 'processing',
  PACKED: 'packed',
  SHIPPED: 'shipped',
  OUT_FOR_DELIVERY: 'out_for_delivery',
  DELIVERED: 'delivered',
  CANCELLED: 'cancelled',
  RETURNED: 'returned',
});

export const ORDER_STATUSES = Object.values(ORDER_STATUS);

const TRANSITIONS = Object.freeze({
  [ORDER_STATUS.PENDING]: [ORDER_STATUS.CONFIRMED, ORDER_STATUS.CANCELLED],
  [ORDER_STATUS.CONFIRMED]: [ORDER_STATUS.PROCESSING, ORDER_STATUS.CANCELLED],
  [ORDER_STATUS.PROCESSING]: [ORDER_STATUS.PACKED, ORDER_STATUS.CANCELLED],
  [ORDER_STATUS.PACKED]: [ORDER_STATUS.SHIPPED, ORDER_STATUS.CANCELLED],
  [ORDER_STATUS.SHIPPED]: [ORDER_STATUS.OUT_FOR_DELIVERY, ORDER_STATUS.DELIVERED],
  [ORDER_STATUS.OUT_FOR_DELIVERY]: [ORDER_STATUS.DELIVERED],
  [ORDER_STATUS.DELIVERED]: [ORDER_STATUS.RETURNED],
  [ORDER_STATUS.CANCELLED]: [],
  [ORDER_STATUS.RETURNED]: [],
});

/** Statuses in which the customer may still cancel the order themselves. */
export const CUSTOMER_CANCELLABLE = Object.freeze([
  ORDER_STATUS.PENDING,
  ORDER_STATUS.CONFIRMED,
  ORDER_STATUS.PROCESSING,
]);

export const canTransition = (from, to) =>
  Boolean(TRANSITIONS[from]?.includes(to));

export const assertTransition = (from, to) => {
  if (!canTransition(from, to)) {
    const err = new Error(`Invalid order status transition: ${from} → ${to}`);
    err.code = 'INVALID_ORDER_TRANSITION';
    throw err;
  }
};

export const isCustomerCancellable = (status) => CUSTOMER_CANCELLABLE.includes(status);

/** Statuses that release reserved inventory back to stock. */
export const releasesStock = (to) => to === ORDER_STATUS.CANCELLED || to === ORDER_STATUS.RETURNED;

export default {
  ORDER_STATUS, ORDER_STATUSES, canTransition, assertTransition,
  isCustomerCancellable, releasesStock, CUSTOMER_CANCELLABLE,
};
