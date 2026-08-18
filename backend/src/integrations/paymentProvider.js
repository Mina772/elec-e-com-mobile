/**
 * Payment provider abstraction. Any provider (Paymob, Stripe, ...) implements:
 *  - initiatePayment({ order, user }) -> { providerOrderId, paymentKey, checkoutUrl }
 *  - verifyCallback({ payload, hmac }) -> { valid, success, transactionId, providerOrderId, amountCents, raw }
 * Registered providers are resolved by name so new gateways plug in without
 * touching order/payment services.
 */
import { paymobProvider } from './paymob/paymobProvider.js';

const registry = new Map();

export const registerProvider = (name, provider) => registry.set(name, provider);

export const getProvider = (name) => {
  const provider = registry.get(name);
  if (!provider) throw new Error(`Unknown payment provider: ${name}`);
  return provider;
};

registerProvider('paymob', paymobProvider);

export default { registerProvider, getProvider };
