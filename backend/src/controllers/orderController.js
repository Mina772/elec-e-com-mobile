import * as orderService from '../services/orderService.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok, created, paginated } from '../utils/apiResponse.js';
import { SHIPPING_METHODS } from '../domain/pricing.js';

export const shippingMethods = asyncHandler(async (_req, res) =>
  ok(res, { methods: Object.values(SHIPPING_METHODS) }));

export const createOrder = asyncHandler(async (req, res) => {
  const idempotencyKey = req.headers['x-idempotency-key'] || req.body.idempotencyKey || null;
  const { order, idempotent } = await orderService.createOrder(req.user._id, { ...req.body, idempotencyKey });
  if (idempotent) return ok(res, { order }, 'Order already created');
  return created(res, { order }, 'Order placed successfully');
});

export const listMyOrders = asyncHandler(async (req, res) =>
  paginated(res, await orderService.listUserOrders(req.user._id, req.query)));

export const getMyOrder = asyncHandler(async (req, res) =>
  ok(res, { order: await orderService.getOrder(req.params.id, { userId: req.user._id }) }));

export const cancelMyOrder = asyncHandler(async (req, res) =>
  ok(res, { order: await orderService.cancelOrder(req.params.id, req.user._id, req.body?.reason) }, 'Order cancelled'));

export const reorder = asyncHandler(async (req, res) =>
  ok(res, await orderService.reorder(req.params.id, req.user._id), 'Items added to cart'));

// ---- Admin ----

export const adminList = asyncHandler(async (req, res) =>
  paginated(res, await orderService.adminListOrders(req.query)));

export const adminGet = asyncHandler(async (req, res) =>
  ok(res, { order: await orderService.getOrder(req.params.id) }));

export const adminUpdateStatus = asyncHandler(async (req, res) => {
  const order = await orderService.updateOrderStatus(req.params.id, req.body, req.user);
  res.locals.auditResourceId = order._id.toString();
  res.locals.auditMeta = { status: req.body.status };
  return ok(res, { order }, 'Order updated');
});
