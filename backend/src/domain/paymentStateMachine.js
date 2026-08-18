/**
 * Payment lifecycle state machine. Guarantees idempotent webhook handling:
 * terminal states can never be overwritten, and duplicate success callbacks
 * are ignored gracefully.
 */

export const PAYMENT_STATUS = Object.freeze({
  PENDING: 'pending',
  PROCESSING: 'processing',
  PAID: 'paid',
  FAILED: 'failed',
  CANCELLED: 'cancelled',
  REFUNDED: 'refunded',
});

export const PAYMENT_STATUSES = Object.values(PAYMENT_STATUS);

const TRANSITIONS = Object.freeze({
  [PAYMENT_STATUS.PENDING]: [PAYMENT_STATUS.PROCESSING, PAYMENT_STATUS.PAID, PAYMENT_STATUS.FAILED, PAYMENT_STATUS.CANCELLED],
  [PAYMENT_STATUS.PROCESSING]: [PAYMENT_STATUS.PAID, PAYMENT_STATUS.FAILED, PAYMENT_STATUS.CANCELLED],
  [PAYMENT_STATUS.PAID]: [PAYMENT_STATUS.REFUNDED],
  [PAYMENT_STATUS.FAILED]: [PAYMENT_STATUS.PROCESSING, PAYMENT_STATUS.PAID], // retry / late success callback
  [PAYMENT_STATUS.CANCELLED]: [PAYMENT_STATUS.PROCESSING],                    // user retries payment
  [PAYMENT_STATUS.REFUNDED]: [],
});

export const canTransition = (from, to) => {
  if (from === to) return false; // duplicate callback → no-op, caller treats as idempotent
  return Boolean(TRANSITIONS[from]?.includes(to));
};

export const isTerminalSuccess = (status) => status === PAYMENT_STATUS.PAID;

/**
 * Decide the outcome of applying a provider callback.
 * @returns {'apply'|'ignore_duplicate'|'reject'}
 */
export const resolveCallback = (currentStatus, incomingStatus) => {
  if (currentStatus === incomingStatus) return 'ignore_duplicate';
  if (currentStatus === PAYMENT_STATUS.PAID && incomingStatus !== PAYMENT_STATUS.REFUNDED) {
    // A paid payment can never be downgraded by a late/duplicate failure callback.
    return 'ignore_duplicate';
  }
  return canTransition(currentStatus, incomingStatus) ? 'apply' : 'reject';
};

export default { PAYMENT_STATUS, PAYMENT_STATUSES, canTransition, isTerminalSuccess, resolveCallback };
