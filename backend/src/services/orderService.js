import { Order, Cart, Coupon, CouponRedemption, User } from '../models/index.js';
import ApiError from '../utils/ApiError.js';
import * as cartService from './cartService.js';
import * as inventoryService from './inventoryService.js';
import * as notificationService from './notificationService.js';
import {
  ORDER_STATUS, assertTransition, isCustomerCancellable, releasesStock,
} from '../domain/orderStateMachine.js';
import { PAYMENT_STATUS } from '../domain/paymentStateMachine.js';
import { parsePagination } from '../utils/pagination.js';
import logger from '../config/logger.js';

const toInventoryLines = (items) =>
  items.map((i) => ({
    productId: i.product,
    variantSku: i.variantSku || null,
    quantity: i.quantity,
    sku: i.sku,
    name: i.name,
  }));

/**
 * Server-authoritative checkout:
 *  1. Re-resolve cart against live catalog (prices, stock, coupon).
 *  2. Reject if anything material changed (client confirms and retries).
 *  3. Atomically reserve inventory.
 *  4. Create the order with server-computed totals.
 *  5. Record coupon redemption.
 * An idempotency key prevents duplicate orders from double-taps/retries.
 */
export const createOrder = async (userId, payload) => {
  const {
    shippingAddress, billingAddress, shippingMethod = 'standard',
    paymentMethod, notes, idempotencyKey = null,
  } = payload;

  if (!['paymob', 'cod'].includes(paymentMethod)) {
    throw ApiError.badRequest('Unsupported payment method');
  }

  if (idempotencyKey) {
    const existing = await Order.findOne({ user: userId, idempotencyKey });
    if (existing) return { order: existing, idempotent: true };
  }

  const cart = await Cart.findOne({ user: userId });
  if (!cart || cart.items.length === 0) throw ApiError.badRequest('Your cart is empty');

  const resolved = await cartService.resolveCart(cart, { shippingMethod, userId });
  const blocking = resolved.issues.filter((i) => ['UNAVAILABLE', 'VARIANT_UNAVAILABLE', 'OUT_OF_STOCK', 'PARTIAL_STOCK'].includes(i.code));
  if (blocking.length) {
    throw ApiError.conflict('Some items in your cart changed. Please review your cart.', blocking);
  }
  if (resolved.couponIssue) {
    throw ApiError.badRequest(resolved.couponIssue.message, [resolved.couponIssue]);
  }
  if (resolved.lines.length === 0) throw ApiError.badRequest('Your cart is empty');

  const items = resolved.lines.map((l) => ({
    product: l.productId,
    variantSku: l.variantSku,
    variantLabel: l.variantLabel,
    name: l.name,
    image: l.image,
    sku: l.sku,
    unitPrice: l.unitPrice,
    quantity: l.quantity,
    lineTotal: l.lineTotal,
  }));

  // Atomic inventory reservation (rolls itself back on partial failure).
  await inventoryService.reserveStock(toInventoryLines(items), `checkout:${userId}`, userId);

  let order;
  try {
    order = await Order.create({
      user: userId,
      items,
      subtotal: resolved.totals.subtotal,
      discount: resolved.totals.discount,
      coupon: resolved.coupon ? { code: resolved.coupon.code, discount: resolved.coupon.discount } : undefined,
      shippingFee: resolved.totals.shippingFee,
      shippingMethod,
      tax: resolved.totals.tax,
      total: resolved.totals.total,
      currency: resolved.currency,
      paymentMethod,
      paymentStatus: PAYMENT_STATUS.PENDING,
      status: ORDER_STATUS.PENDING,
      shippingAddress,
      billingAddress: billingAddress || shippingAddress,
      notes,
      idempotencyKey,
    });
  } catch (err) {
    await inventoryService.releaseStock(toInventoryLines(items), `checkout-rollback:${userId}`, userId);
    if (err.code === 11000 && idempotencyKey) {
      const existing = await Order.findOne({ user: userId, idempotencyKey });
      if (existing) return { order: existing, idempotent: true };
    }
    throw err;
  }

  // Coupon redemption + atomic usage counter (guarded against races).
  if (resolved.coupon) {
    const updated = await Coupon.findOneAndUpdate(
      {
        code: resolved.coupon.code,
        isActive: true,
        $or: [{ usageLimit: null }, { $expr: { $lt: ['$usedCount', '$usageLimit'] } }],
      },
      { $inc: { usedCount: 1 } },
      { new: true }
    );
    if (!updated) {
      await inventoryService.releaseStock(toInventoryLines(items), order.orderNumber, userId);
      await Order.deleteOne({ _id: order._id });
      throw ApiError.conflict('Coupon is no longer available');
    }
    await CouponRedemption.create({
      coupon: updated._id, code: updated.code, user: userId, order: order._id, discount: resolved.coupon.discount,
    });
  }

  // COD orders are confirmed immediately; paymob orders await payment.
  if (paymentMethod === 'cod') {
    order.status = ORDER_STATUS.CONFIRMED;
    order.statusHistory.push({ status: ORDER_STATUS.CONFIRMED, at: new Date(), note: 'Cash on delivery — order confirmed' });
    await order.save();
    await inventoryService.commitSale(toInventoryLines(items), order.orderNumber);
  }

  // Clear cart after successful order creation.
  cart.items = [];
  cart.couponCode = null;
  await cart.save();

  notificationService.notify(userId, {
    title: 'Order placed',
    message: `Your order ${order.orderNumber} has been placed successfully.`,
    type: 'order',
    metadata: { orderId: order._id, orderNumber: order.orderNumber },
  }).catch((e) => logger.warn(e.message));

  return { order, idempotent: false };
};

export const listUserOrders = async (userId, query) => {
  const { page, limit, skip } = parsePagination(query);
  const filter = { user: userId };
  if (query.status) filter.status = query.status;
  const [items, total] = await Promise.all([
    Order.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit).lean(),
    Order.countDocuments(filter),
  ]);
  return { items, page, limit, total };
};

export const getOrder = async (orderId, { userId = null } = {}) => {
  const order = await Order.findById(orderId).populate('user', 'name email phone');
  if (!order) throw ApiError.notFound('Order not found');
  if (userId && order.user._id.toString() !== userId.toString()) {
    throw ApiError.forbidden('This order does not belong to you');
  }
  return order;
};

/** Customer-initiated cancellation (only in early states). */
export const cancelOrder = async (orderId, userId, reason = 'Cancelled by customer') => {
  const order = await getOrder(orderId, { userId });
  if (!isCustomerCancellable(order.status)) {
    throw ApiError.conflict(`Order can no longer be cancelled (status: ${order.status})`);
  }
  assertTransition(order.status, ORDER_STATUS.CANCELLED);
  order.status = ORDER_STATUS.CANCELLED;
  order.cancelledReason = reason;
  order.statusHistory.push({ status: ORDER_STATUS.CANCELLED, at: new Date(), note: reason, actor: userId });
  if (order.paymentStatus === PAYMENT_STATUS.PENDING) order.paymentStatus = PAYMENT_STATUS.CANCELLED;
  await order.save();
  await inventoryService.releaseStock(toInventoryLines(order.items), order.orderNumber, userId);

  notificationService.notify(userId, {
    title: 'Order cancelled',
    message: `Order ${order.orderNumber} has been cancelled.`,
    type: 'order',
    metadata: { orderId: order._id },
  }).catch((e) => logger.warn(e.message));
  return order;
};

/** Admin/staff status update through the state machine. */
export const updateOrderStatus = async (orderId, { status, note, trackingNumber, carrier }, actor) => {
  const order = await Order.findById(orderId);
  if (!order) throw ApiError.notFound('Order not found');

  if (status && status !== order.status) {
    try {
      assertTransition(order.status, status);
    } catch (err) {
      throw ApiError.conflict(err.message);
    }
    const previous = order.status;
    order.status = status;
    order.statusHistory.push({ status, note: note || null, actor: actor?._id || null, at: new Date() });
    if (status === ORDER_STATUS.DELIVERED) order.deliveredAt = new Date();
    if (releasesStock(status) && previous !== ORDER_STATUS.DELIVERED) {
      await inventoryService.releaseStock(toInventoryLines(order.items), order.orderNumber, actor?._id, status === ORDER_STATUS.RETURNED ? 'return' : 'release');
    }
    notificationService.notify(order.user, {
      title: 'Order update',
      message: `Order ${order.orderNumber} is now ${status.replace(/_/g, ' ')}.`,
      type: 'order',
      metadata: { orderId: order._id, status },
    }).catch((e) => logger.warn(e.message));
  }
  if (trackingNumber !== undefined) order.trackingNumber = trackingNumber;
  if (carrier !== undefined) order.carrier = carrier;
  await order.save();
  return order;
};

/** Re-add a past order's items to the user's cart. */
export const reorder = async (orderId, userId) => {
  const order = await getOrder(orderId, { userId });
  const cart = (await Cart.findOne({ user: userId })) || (await Cart.create({ user: userId, items: [] }));
  for (const item of order.items) {
    const existing = cart.items.find(
      (i) => i.product.toString() === item.product.toString() && (i.variantSku || null) === (item.variantSku || null)
    );
    if (existing) existing.quantity = Math.min(existing.quantity + item.quantity, 99);
    else cart.items.push({ product: item.product, variantSku: item.variantSku, quantity: item.quantity });
  }
  await cart.save();
  return cartService.getCart(userId);
};

/** Admin listing with search & filters. */
export const adminListOrders = async (query) => {
  const { page, limit, skip } = parsePagination(query);
  const filter = {};
  if (query.status) filter.status = query.status;
  if (query.paymentStatus) filter.paymentStatus = query.paymentStatus;
  if (query.paymentMethod) filter.paymentMethod = query.paymentMethod;
  if (query.q) {
    const re = new RegExp(String(query.q).replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');
    const users = await User.find({ $or: [{ email: re }, { name: re }] }).select('_id').limit(50);
    filter.$or = [{ orderNumber: re }, { user: { $in: users.map((u) => u._id) } }];
  }
  if (query.from || query.to) {
    filter.createdAt = {};
    if (query.from) filter.createdAt.$gte = new Date(query.from);
    if (query.to) filter.createdAt.$lte = new Date(query.to);
  }
  const [items, total] = await Promise.all([
    Order.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit)
      .populate('user', 'name email').lean(),
    Order.countDocuments(filter),
  ]);
  return { items, page, limit, total };
};

export default {
  createOrder, listUserOrders, getOrder, cancelOrder, updateOrderStatus, reorder, adminListOrders,
};
