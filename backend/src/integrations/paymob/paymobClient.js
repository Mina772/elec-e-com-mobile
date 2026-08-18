import crypto from 'node:crypto';
import { env } from '../../config/env.js';
import ApiError from '../../utils/ApiError.js';
import logger from '../../config/logger.js';

/**
 * Low-level Paymob Accept API client (uses global fetch — Node >= 18).
 * Docs: https://developers.paymob.com
 *
 * Flow (classic 3-step):
 *  1. POST /api/auth/tokens            -> auth token
 *  2. POST /api/ecommerce/orders       -> paymob order id
 *  3. POST /api/acceptance/payment_keys -> payment key for iframe/SDK
 */
export class PaymobClient {
  constructor(config = env.paymob) {
    this.config = config;
  }

  get isConfigured() {
    return Boolean(this.config.apiKey && this.config.integrationId);
  }

  async #post(path, body) {
    const res = await fetch(`${this.config.baseUrl}${path}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(15000),
    });
    if (!res.ok) {
      const text = await res.text().catch(() => '');
      logger.error(`Paymob API error ${res.status} on ${path}: ${text.slice(0, 500)}`);
      throw ApiError.upstream('Payment provider request failed');
    }
    return res.json();
  }

  async authenticate() {
    const data = await this.#post('/api/auth/tokens', { api_key: this.config.apiKey });
    return data.token;
  }

  async createOrder(authToken, { amountCents, currency, merchantOrderId, items }) {
    return this.#post('/api/ecommerce/orders', {
      auth_token: authToken,
      delivery_needed: false,
      amount_cents: amountCents,
      currency,
      merchant_order_id: merchantOrderId,
      items: items.map((i) => ({
        name: i.name.slice(0, 50),
        amount_cents: i.amountCents,
        quantity: i.quantity,
      })),
    });
  }

  async createPaymentKey(authToken, { amountCents, currency, paymobOrderId, billing, expiresInSeconds = 3600 }) {
    const data = await this.#post('/api/acceptance/payment_keys', {
      auth_token: authToken,
      amount_cents: amountCents,
      expiration: expiresInSeconds,
      order_id: paymobOrderId,
      currency,
      integration_id: Number(this.config.integrationId),
      billing_data: {
        first_name: billing.firstName || 'NA',
        last_name: billing.lastName || 'NA',
        email: billing.email || 'na@example.com',
        phone_number: billing.phone || 'NA',
        street: billing.street || 'NA',
        building: billing.building || 'NA',
        apartment: billing.apartment || 'NA',
        floor: 'NA',
        city: billing.city || 'NA',
        state: billing.state || 'NA',
        country: billing.country || 'EG',
        postal_code: billing.postalCode || 'NA',
        shipping_method: 'NA',
      },
    });
    return data.token;
  }

  buildIframeUrl(paymentKey) {
    return `${this.config.baseUrl}/api/acceptance/iframes/${this.config.iframeId}?payment_token=${paymentKey}`;
  }

  /**
   * Verify webhook HMAC-SHA512 per Paymob spec: concatenate the transaction
   * fields in lexicographic key order and compare with the provided hmac.
   */
  verifyHmac(payload, providedHmac) {
    if (!this.config.hmacSecret) return false;
    const obj = payload.obj || payload;
    const keys = [
      'amount_cents', 'created_at', 'currency', 'error_occured', 'has_parent_transaction',
      'id', 'integration_id', 'is_3d_secure', 'is_auth', 'is_capture', 'is_refunded',
      'is_standalone_payment', 'is_voided', 'order.id', 'owner', 'pending',
      'source_data.pan', 'source_data.sub_type', 'source_data.type', 'success',
    ];
    const lookup = (o, dotted) => dotted.split('.').reduce((acc, k) => (acc == null ? acc : acc[k]), o);
    const concatenated = keys.map((k) => {
      const v = lookup(obj, k);
      return v === undefined || v === null ? '' : String(v);
    }).join('');
    const computed = crypto
      .createHmac('sha512', this.config.hmacSecret)
      .update(concatenated)
      .digest('hex');
    try {
      return crypto.timingSafeEqual(Buffer.from(computed), Buffer.from(String(providedHmac || '')));
    } catch {
      return false;
    }
  }
}

export const paymobClient = new PaymobClient();
export default paymobClient;
