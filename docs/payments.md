# Payments — Paymob Integration

## Overview

Payments are **server-authoritative**. The mobile client never decides whether a
payment succeeded — it only opens the hosted checkout and then polls the backend,
which is updated exclusively by the verified Paymob webhook.

Provider abstraction lives in `backend/src/integrations/paymob/` behind
`services/paymentService.js`, so additional providers (Stripe, Fawry, …) can be
added by implementing the same interface (`createPaymentSession`,
`verifyCallback`, `parseCallback`).

## Flow

```text
Flutter app                Backend                          Paymob
    │  POST /orders            │                               │
    │─────────────────────────▶│ recompute totals, reserve     │
    │        {order}           │ stock, create Order           │
    │◀─────────────────────────│                               │
    │  POST /payments/orders/:id/initiate                      │
    │─────────────────────────▶│ 1. auth token                 │
    │                          │──────────────────────────────▶│
    │                          │ 2. register order             │
    │                          │──────────────────────────────▶│
    │                          │ 3. payment key                │
    │                          │──────────────────────────────▶│
    │   {checkoutUrl}          │ create Payment (pending)      │
    │◀─────────────────────────│                               │
    │  open WebView → hosted checkout ─────────────────────────▶
    │                          │   webhook (transaction)       │
    │                          │◀──────────────────────────────│
    │                          │ verify HMAC-SHA512            │
    │                          │ dedup by transactionId        │
    │                          │ update Payment + Order        │
    │  GET /payments/orders/:id/status  (poll)                 │
    │─────────────────────────▶│                               │
    │  {paymentStatus: paid}   │                               │
    │◀─────────────────────────│                               │
```

## Steps in detail

1. **Order creation** (`orderService.createOrder`) — totals are recomputed from
   the persisted cart and live product prices; coupon re-validated; stock
   atomically reserved. Client-sent amounts are ignored entirely.
2. **Initiate** (`POST /payments/orders/:orderId/initiate`) — three-legged Paymob
   handshake (auth token → order registration → payment key). Amount is sent in
   **cents**. Response: `{paymentId, checkoutUrl, paymentKey, amount, currency}`.
   Re-initiating a pending/failed payment reuses or replaces the session safely
   (retry-payment support).
3. **Hosted checkout** — the app opens `checkoutUrl` (Paymob iframe URL built
   from `PAYMOB_IFRAME_ID`) in a WebView.
4. **Webhook** (`POST /api/v1/payments/webhooks/paymob`) —
   - Rebuilds the HMAC-SHA512 signature from Paymob's documented ordered field
     list and compares with `timingSafeEqual`. Invalid HMAC ⇒ 401, ignored.
   - Deduplicates by provider `transactionId` — duplicate/late callbacks are
     acknowledged but not reprocessed.
   - `success=true` ⇒ Payment `paid`, Order `confirmed`, reserved stock
     committed, notification emitted.
   - `success=false` ⇒ Payment `failed` (+ failure reason), stock stays reserved
     until retry window/cancellation releases it.
   - All transitions go through the payment/order state machines — illegal
     jumps are rejected.
5. **Status polling** (`GET /payments/orders/:orderId/status`) — the app polls
   after the WebView closes and renders success / failed / pending UI. A
   "payment succeeded but callback delayed" case simply shows *pending* until
   the webhook lands.

## Edge cases covered

| Case | Behaviour |
|---|---|
| Duplicate webhook | transactionId dedup — processed once |
| Failed payment | Payment `failed`, retry endpoint available |
| Cancelled checkout / user closes WebView | Payment stays `pending`; retry or auto-release on order cancellation |
| Delayed callback | status endpoint reports `pending`; webhook reconciles later |
| Tampered callback | HMAC mismatch → rejected |
| Double initiation | existing pending session reused |
| COD orders | no Paymob session; Order `pending` → staff confirm |

## Configuration (`.env`)

```env
PAYMOB_API_KEY=            # Paymob dashboard → Settings → Account info
PAYMOB_INTEGRATION_ID=     # card integration ID
PAYMOB_IFRAME_ID=          # iframe ID for hosted checkout
PAYMOB_HMAC_SECRET=        # dashboard → Settings → HMAC
PAYMOB_BASE_URL=https://accept.paymob.com
PAYMOB_CURRENCY=EGP
```

Set the transaction **callback URL** in the Paymob dashboard to:
`https://<your-domain>/api/v1/payments/webhooks/paymob`

Secrets live only in environment variables — never in code, logs, or the mobile
apps. Webhook payloads are stored with sensitive fields pruned.
