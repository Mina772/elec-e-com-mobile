# ElectroMart REST API Reference

Base URL: `http://<host>:<port>/api/v1`

## Conventions

**Success envelope**

```json
{ "success": true, "data": { }, "message": "..." }
```

**Paginated envelope**

```json
{
  "success": true,
  "data": { "items": [] },
  "message": "...",
  "meta": { "pagination": { "page": 1, "limit": 20, "total": 52, "totalPages": 3 } }
}
```

**Error envelope**

```json
{ "success": false, "error": { "code": "VALIDATION_ERROR", "message": "...", "details": [] } }
```

**Auth** — send `Authorization: Bearer <accessToken>`. Refresh tokens are rotated on every refresh.
Common query params for lists: `page`, `limit`, `q` (search), `sort`.

---

## Auth — `/auth`

| Method | Path | Auth | Notes |
|---|---|---|---|
| POST | `/auth/register` | — | `{name, email, password, phone?}` → `{user, tokens}` |
| POST | `/auth/login` | — | `{email, password}` → `{user, tokens:{accessToken, refreshToken}}` |
| POST | `/auth/refresh` | — | `{refreshToken}` → new token pair (rotation; reuse detection) |
| POST | `/auth/logout` | ✔ | `{refreshToken}` revokes the session |
| POST | `/auth/forgot-password` | — | `{email}` → issues reset token (email architecture) |
| POST | `/auth/reset-password` | — | `{token, password}` |
| POST | `/auth/change-password` | ✔ | `{currentPassword, newPassword}` |
| POST | `/auth/verify-email` | — | `{token}` |
| GET | `/auth/me` | ✔ | current profile → `{user}` |
| DELETE | `/auth/account` | ✔ | account deletion (`{password}` required; deactivates + revokes sessions) |

## Users — `/users`

| Method | Path | Auth | Notes |
|---|---|---|---|
| PATCH | `/users/me` | ✔ | `{name?, phone?, avatar?, preferences?}` |
| GET | `/users/me/addresses` | ✔ | → `{addresses}` |
| POST | `/users/me/addresses` | ✔ | `{fullName*, phone*, street*, city*, label?, building?, apartment?, state?, postalCode?, country?, isDefault?}` |
| PATCH | `/users/me/addresses/:addressId` | ✔ | partial update |
| DELETE | `/users/me/addresses/:addressId` | ✔ | |

## Products — `/products`

| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/products` | — | Paginated. Filters: `q, category, brand, minPrice, maxPrice, minRating, inStock, onSale, ram, storage, screenSize, color, connectivity, os, featured`. `sort`: `relevance, newest, price_asc, price_desc, rating, popularity, discount` |
| GET | `/products/suggestions?q=` | — | → `{products, brands, categories}` (light autocomplete payloads) |
| GET | `/products/:idOrSlug` | — | → `{product, related}` |
| GET | `/products/:idOrSlug/reviews` | — | Paginated approved reviews; `sort`: `newest, rating_desc, rating_asc, helpful` |

Product images are objects: `{url, thumbnailUrl, alt, isPrimary, sortOrder}`.
Specifications are entries: `{group, key, value}`. Money fields: `price`,
`discountPrice`, `compareAtPrice`; virtuals `effectivePrice`, `discountPercent`, `inStock`.

## Catalog — `/categories`, `/brands`, `/banners`

| Method | Path | Notes |
|---|---|---|
| GET | `/categories` | → `{categories}` (active, sorted) |
| GET | `/categories/:slug` | → `{category}` |
| GET | `/brands` | → `{brands}` |
| GET | `/banners?placement=hero|promo|flash` | → `{banners}` (active, scheduled) |

## Cart — `/cart` (auth)

| Method | Path | Notes |
|---|---|---|
| GET | `/cart` | Resolved cart view (see below) |
| POST | `/cart/items` | `{productId*, quantity?, variantSku?}` |
| PATCH | `/cart/items` | `{productId*, quantity* (0 removes), variantSku?}` |
| DELETE | `/cart/items/:productId?variantSku=` | remove line |
| DELETE | `/cart` | clear |
| POST | `/cart/coupon` | `{code}` — validated server-side |
| DELETE | `/cart/coupon` | |

Cart view: `{cartId, couponCode, lines:[{productId, variantSku, variantLabel, name, sku, image, slug, unitPrice, quantity, lineTotal, available}], totals:{subtotal, discount, shippingFee, tax, total, itemCount}, coupon, couponIssue, issues:[{productId, code, message}], shippingMethod, currency}`.
Issue codes: `UNAVAILABLE`, `VARIANT_UNAVAILABLE`, `OUT_OF_STOCK`, `PARTIAL_STOCK`.
All prices are recomputed server-side on every read — client prices are never trusted.

## Wishlist — `/wishlist` (auth)

| Method | Path | Notes |
|---|---|---|
| GET | `/wishlist` | → `{products}` |
| POST | `/wishlist` | `{productId}` |
| DELETE | `/wishlist/:productId` | |
| POST | `/wishlist/:productId/move-to-cart` | |

## Orders — `/orders` (auth)

| Method | Path | Notes |
|---|---|---|
| GET | `/orders/shipping-methods` | → `{methods:[{id, label, fee, freeOver?}]}` — standard 60 / express 120 / pickup 0 EGP; free ≥ 5000 EGP; VAT 14% |
| POST | `/orders` | `{shippingAddress*, billingAddress?, shippingMethod?, paymentMethod* (paymob|cod), notes?}` + optional `X-Idempotency-Key` header → `{order}` (201; 200 with same order on idempotent replay) |
| GET | `/orders` | Paginated own orders; `status` filter |
| GET | `/orders/:id` | → `{order}` |
| POST | `/orders/:id/cancel` | `{reason?}` — only pending/confirmed/processing; releases stock, voids/refund-flags payment |
| POST | `/orders/:id/reorder` | copies items back into cart → cart view |

Order statuses: `pending → confirmed → processing → packed → shipped → out_for_delivery → delivered`, plus `cancelled`, `returned`. Transitions are enforced by a server-side state machine; `statusHistory` records `{status, at, note}`.

## Payments — `/payments`

| Method | Path | Auth | Notes |
|---|---|---|---|
| POST | `/payments/orders/:orderId/initiate` | ✔ | Creates/reuses Paymob session → `{paymentId, checkoutUrl, paymentKey, amount, currency}` |
| GET | `/payments/orders/:orderId/status` | ✔ | → `{orderId, orderNumber, orderStatus, paymentStatus, transactionId, failureReason}` |
| GET | `/payments` | ✔ | own payment history |
| POST | `/payments/webhooks/paymob` | HMAC | Paymob transaction callback. HMAC-SHA512 verified; idempotent (duplicate callbacks are no-ops) |

## Reviews — `/reviews` (auth)

| Method | Path | Notes |
|---|---|---|
| POST | `/reviews` | `{productId*, rating* 1–5, title?, comment?, images?}` — one review per user per product; `isVerifiedPurchase` derived from delivered orders |
| DELETE | `/reviews/:id` | delete own review |
| POST | `/reviews/:id/helpful` | helpful vote |

## Notifications — `/notifications` (auth)

| Method | Path | Notes |
|---|---|---|
| GET | `/notifications?unread=true` | → `{items, page, limit, total, unreadCount}` |
| POST | `/notifications/:id/read` | |
| POST | `/notifications/read-all` | |

## Uploads — `/uploads` (staff)

| Method | Path | Notes |
|---|---|---|
| POST | `/uploads/images` | multipart, field `images` (≤6 files, images only, size-limited) → `{files:[{url, filename, size}]}` |

## Admin — `/admin/*` (RBAC-protected)

Roles: `customer`, `support`, `inventory_manager`, `manager`, `admin`.
Every route enforces permissions server-side; all mutations are audit-logged.

| Method | Path | Min role | Notes |
|---|---|---|---|
| GET | `/admin/dashboard` | support | KPIs: `revenue, averageOrderValue, paidOrders, totalOrders, pendingOrders, customers, products, failedPayments, lowStockProducts[], recentOrders[], topProducts[]` |
| GET | `/admin/analytics/sales?granularity=day|week|month` | manager | → `{series:[{period, revenue, orders, items}]}` |
| GET/POST | `/admin/products` | manager | paginated list (`q`, `category`, `brand`, `active`) / create |
| PATCH/DELETE | `/admin/products/:id` | manager | update / soft-delete |
| GET | `/admin/orders` | support | `q`, `status`, `paymentStatus` filters |
| GET/PATCH | `/admin/orders/:id` | support | detail / `{status?, note?, trackingNumber?, carrier?}` |
| GET | `/admin/users` | support | `q`, `role` filters |
| PATCH | `/admin/users/:id/status` | manager | `{isActive}` |
| PATCH | `/admin/users/:id/role` | admin | `{role}` |
| GET | `/admin/inventory/low-stock` | inventory_manager | → `{products}` |
| POST | `/admin/inventory/adjust` | inventory_manager | `{productId*, delta*, variantSku?, note?}` — atomic, oversell-safe |
| GET | `/admin/inventory/history?productId=` | inventory_manager | paginated transactions |
| CRUD | `/admin/categories`, `/admin/brands`, `/admin/banners` | manager | `?all=true` returns unpaginated `{categories}` / `{brands}` / `{banners}` |
| CRUD | `/admin/coupons` | manager | percentage/fixed, min order, max discount, usage + per-user limits, schedule |
| GET/PATCH | `/admin/reviews` | support | moderation queue; `{status: approved|rejected}` |
| GET | `/admin/audit-logs` | admin | actor, action, resource, metadata, timestamp |

## Error codes

`VALIDATION_ERROR` 400 · `UNAUTHORIZED` 401 · `FORBIDDEN` 403 · `NOT_FOUND` 404 ·
`CONFLICT` 409 · `RATE_LIMITED` 429 · `PAYMENT_ERROR` 402/502 · `INTERNAL_ERROR` 500.
Stack traces are never returned in production (`NODE_ENV=production`).
