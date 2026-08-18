import { Payment, Order } from '../models/index.js';
import ApiError from '../utils/ApiError.js';
import { getProvider } from '../integrations/paymentProvider.js';
import { PAYMENT_STATUS, resolveCallback } from '../domain/paymentStateMachine.js';
import { ORDER_STATUS, assertTransition } from '../domain/orderStateMachine.js';
import * as inventoryService from './inventoryService.js';
import * as notificationService from './notificationService.js';
import { toCents } from '../domain/money.js';
import { redact } from '../config/logger.js';
import logger from '../config/logger.js';

/**
 * Initiate (or retry) payment for an order. Amount is always the trusted
 * server-side order total. Returns the provider checkout URL / payment key
 * for the Flutter app to open in a WebView.
 */
export const initiatePayment = async (orderId, user) => {
  const order = await Order.findById(orderId);
  if (!order) throw ApiError.notFound('Order not found');
  if (order.user.toString() !== user._id.toString()) throw ApiError.forbidden();
  if (order.paymentMethod !== 'paymob') throw ApiError.badRequest('This order does not use online payment');
  if (order.paymentStatus === PAYMENT_STATUS.PAID) throw ApiError.conflict('Order is already paid');
  if ([ORDER_STATUS.CANCELLED, ORDER_STATUS.RETURNED].includes(order.status)) {
    throw ApiError.conflict('Order is no longer payable');
  }

  const provider = getProvider('paymob');
  const session = await provider.initiatePayment({ order, user });

  const payment = await Payment.create({
    order: order._id,
    user: user._id,
    provider: 'paymob',
    providerOrderId: session.providerOrderId,
    paymentKey: session.paymentKey,
    amountCents: session.amountCents,
    currency: order.currency,
    status: PAYMENT_STATUS.PROCESSING,
  });

  order.paymentStatus = PAYMENT_STATUS.PROCESSING;
  order.paymentTransactionRef = session.providerOrderId;
  await order.save();

  return {
    paymentId: payment._id,
    checkoutUrl: session.checkoutUrl,
    paymentKey: session.paymentKey,
    amount: order.total,
    currency: order.currency,
  };
};

/**
 * Process a Paymob webhook/transaction callback. Fully idempotent:
 *  - HMAC must verify (otherwise 401, nothing recorded as valid)
 *  - duplicate callbacks are acknowledged but ignored
 *  - a paid payment can never be downgraded
 *  - amount mismatch => flagged, payment NOT marked paid
 */
export const handleProviderCallback = async (providerName, { payload, hmac }) => {
  const provider = getProvider(providerName);
  const result = provider.verifyCallback({ payload, hmac });

  if (!result.valid) {
    logger.warn('Payment callback rejected: invalid HMAC signature');
    throw ApiError.unauthorized('Invalid callback signature');
  }

  const payment = await Payment.findOne({
    provider: providerName,
    providerOrderId: result.providerOrderId,
  }).sort({ createdAt: -1 });
  if (!payment) {
    logger.warn(`Payment callback for unknown provider order ${result.providerOrderId}`);
    throw ApiError.notFound('Payment session not found');
  }

  // Duplicate transaction guard.
  if (result.transactionId && payment.transactionId === result.transactionId
      && payment.status === PAYMENT_STATUS.PAID) {
    payment.callbacks.push({ success: result.success, transactionId: result.transactionId, hmacValid: true, outcome: 'ignore_duplicate', raw: redact(result.raw) });
    await payment.save();
    return { outcome: 'ignore_duplicate', payment };
  }

  let incomingStatus;
  if (result.success) incomingStatus = PAYMENT_STATUS.PAID;
  else if (result.pending) incomingStatus = PAYMENT_STATUS.PROCESSING;
  else incomingStatus = PAYMENT_STATUS.FAILED;

  // Server-side amount verification.
  if (incomingStatus === PAYMENT_STATUS.PAID && result.amountCents != null
      && result.amountCents !== payment.amountCents) {
    logger.error(`Payment amount mismatch for order ${payment.order}: expected ${payment.amountCents}, got ${result.amountCents}`);
    incomingStatus = PAYMENT_STATUS.FAILED;
    payment.failureReason = 'AMOUNT_MISMATCH';
  }

  const outcome = resolveCallback(payment.status, incomingStatus);
  payment.callbacks.push({
    success: result.success, transactionId: result.transactionId,
    hmacValid: true, outcome, raw: redact(result.raw),
  });

  if (outcome === 'apply') {
    payment.status = incomingStatus;
    if (result.transactionId) payment.transactionId = result.transactionId;
    if (incomingStatus === PAYMENT_STATUS.PAID) payment.paidAt = new Date();
    if (incomingStatus === PAYMENT_STATUS.FAILED && !payment.failureReason) {
      payment.failureReason = result.errorOccured ? 'PROVIDER_ERROR' : 'DECLINED';
    }
  }
  await payment.save();

  if (outcome === 'apply') {
    await syncOrderWithPayment(payment);
  }
  return { outcome, payment };
};

/** Reflect payment state onto the order + inventory + notifications. */
const syncOrderWithPayment = async (payment) => {
  const order = await Order.findById(payment.order);
  if (!order) return;

  if (payment.status === PAYMENT_STATUS.PAID && order.paymentStatus !== PAYMENT_STATUS.PAID) {
    order.paymentStatus = PAYMENT_STATUS.PAID;
    order.paymentTransactionRef = payment.transactionId || order.paymentTransactionRef;
    if (order.status === ORDER_STATUS.PENDING) {
      assertTransition(order.status, ORDER_STATUS.CONFIRMED);
      order.status = ORDER_STATUS.CONFIRMED;
      order.statusHistory.push({ status: ORDER_STATUS.CONFIRMED, at: new Date(), note: 'Payment confirmed' });
      await inventoryService.commitSale(
        order.items.map((i) => ({ productId: i.product, variantSku: i.variantSku, quantity: i.quantity, sku: i.sku })),
        order.orderNumber
      );
    }
    await order.save();
    notificationService.notify(order.user, {
      title: 'Payment confirmed',
      message: `Payment for order ${order.orderNumber} was successful.`,
      type: 'payment',
      metadata: { orderId: order._id },
    }).catch((e) => logger.warn(e.message));
  } else if (payment.status === PAYMENT_STATUS.FAILED) {
    if (order.paymentStatus !== PAYMENT_STATUS.PAID) {
      order.paymentStatus = PAYMENT_STATUS.FAILED;
      await order.save();
      notificationService.notify(order.user, {
        title: 'Payment failed',
        message: `Payment for order ${order.orderNumber} failed. You can retry from your orders.`,
        type: 'payment',
        metadata: { orderId: order._id },
      }).catch((e) => logger.warn(e.message));
    }
  }
};

/** Client-initiated status poll after returning from the Paymob WebView. */
export const getPaymentStatus = async (orderId, user) => {
  const order = await Order.findById(orderId);
  if (!order) throw ApiError.notFound('Order not found');
  if (order.user.toString() !== user._id.toString()) throw ApiError.forbidden();
  const payment = await Payment.findOne({ order: order._id }).sort({ createdAt: -1 });
  return {
    orderId: order._id,
    orderNumber: order.orderNumber,
    orderStatus: order.status,
    paymentStatus: order.paymentStatus,
    transactionId: payment?.transactionId || null,
    failureReason: payment?.failureReason || null,
  };
};

export const listUserPayments = async (userId, { page = 1, limit = 20 } = {}) => {
  const [items, total] = await Promise.all([
    Payment.find({ user: userId }).sort({ createdAt: -1 })
      .skip((page - 1) * limit).limit(limit)
      .populate('order', 'orderNumber total status').lean(),
    Payment.countDocuments({ user: userId }),
  ]);
  return { items, total, page, limit };
};

export default { initiatePayment, handleProviderCallback, getPaymentStatus, listUserPayments };
