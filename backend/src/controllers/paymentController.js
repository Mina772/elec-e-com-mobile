import * as paymentService from '../services/paymentService.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok } from '../utils/apiResponse.js';
import { parsePagination } from '../utils/pagination.js';

export const initiate = asyncHandler(async (req, res) =>
  ok(res, await paymentService.initiatePayment(req.params.orderId, req.user), 'Payment session created'));

export const status = asyncHandler(async (req, res) =>
  ok(res, await paymentService.getPaymentStatus(req.params.orderId, req.user)));

export const myPayments = asyncHandler(async (req, res) => {
  const { page, limit } = parsePagination(req.query);
  return ok(res, await paymentService.listUserPayments(req.user._id, { page, limit }));
});

/**
 * Paymob server-to-server webhook (transaction processed callback).
 * HMAC comes either as ?hmac= query param or in the body.
 */
export const paymobWebhook = asyncHandler(async (req, res) => {
  const hmac = req.query.hmac || req.body.hmac;
  const { outcome } = await paymentService.handleProviderCallback('paymob', {
    payload: req.body,
    hmac,
  });
  return ok(res, { outcome }, 'Callback processed');
});
