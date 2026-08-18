import { paymobClient } from './paymobClient.js';
import { toCents } from '../../domain/money.js';
import { env } from '../../config/env.js';
import ApiError from '../../utils/ApiError.js';

/** Paymob implementation of the payment-provider contract. */
export const paymobProvider = {
  name: 'paymob',

  get isConfigured() {
    return paymobClient.isConfigured;
  },

  /**
   * Create a Paymob payment session for a server-computed order total.
   * Amounts are ALWAYS derived from the trusted order document.
   */
  async initiatePayment({ order, user }) {
    if (!paymobClient.isConfigured) {
      throw ApiError.upstream('Payment provider is not configured. Set PAYMOB_* environment variables.');
    }
    const authToken = await paymobClient.authenticate();
    const amountCents = toCents(order.total);

    const paymobOrder = await paymobClient.createOrder(authToken, {
      amountCents,
      currency: order.currency || env.paymob.currency,
      merchantOrderId: `${order.orderNumber}-${Date.now()}`, // unique per attempt to allow retries
      items: order.items.map((i) => ({
        name: i.name,
        amountCents: toCents(i.unitPrice),
        quantity: i.quantity,
      })),
    });

    const [firstName, ...rest] = (order.shippingAddress?.fullName || user.name || 'Customer').split(' ');
    const paymentKey = await paymobClient.createPaymentKey(authToken, {
      amountCents,
      currency: order.currency || env.paymob.currency,
      paymobOrderId: paymobOrder.id,
      billing: {
        firstName,
        lastName: rest.join(' ') || firstName,
        email: user.email,
        phone: order.shippingAddress?.phone || user.phone,
        street: order.shippingAddress?.street,
        building: order.shippingAddress?.building,
        apartment: order.shippingAddress?.apartment,
        city: order.shippingAddress?.city,
        state: order.shippingAddress?.state,
        postalCode: order.shippingAddress?.postalCode,
        country: 'EG',
      },
    });

    return {
      providerOrderId: String(paymobOrder.id),
      paymentKey,
      checkoutUrl: paymobClient.buildIframeUrl(paymentKey),
      amountCents,
    };
  },

  /**
   * Validate a webhook/callback. HMAC verification is mandatory —
   * success is NEVER trusted from the mobile client.
   */
  verifyCallback({ payload, hmac }) {
    const valid = paymobClient.verifyHmac(payload, hmac);
    const obj = payload.obj || payload;
    return {
      valid,
      success: obj.success === true || obj.success === 'true',
      pending: obj.pending === true || obj.pending === 'true',
      transactionId: obj.id != null ? String(obj.id) : null,
      providerOrderId: obj.order?.id != null ? String(obj.order.id) : null,
      amountCents: obj.amount_cents != null ? Number(obj.amount_cents) : null,
      errorOccured: obj.error_occured === true,
      raw: obj,
    };
  },
};

export default paymobProvider;
