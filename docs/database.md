# ElectroMart Database Design (MongoDB + Mongoose)

Document-oriented schema optimized for read-heavy storefront traffic with
server-authoritative pricing and stock. All models live in `backend/src/models/`.

## Collections

### User (`User.js`)
`name, email (unique, lowercase), phone, passwordHash (select:false), role (customer|support|inventory_manager|manager|admin), avatar, addresses[] (embedded: label, fullName, phone, street, building, apartment, city, state, postalCode, country, isDefault), preferences, isActive, isEmailVerified, timestamps`.
`toSafeJSON()` strips all credential material. Password hashing: scrypt with per-user random salt (timing-safe verify).

### RefreshToken (`RefreshToken.js`)
`user, tokenHash (sha256; raw token never stored), family, expiresAt (TTL index), revokedAt, replacedBy, userAgent, ip`. Token **rotation with reuse detection** — reusing a rotated token revokes the whole family.

### Product (`Product.js`)
`name, slug (unique), sku (unique), brand→Brand, category→Category, description, specifications[{group,key,value}], price, compareAtPrice, discountPrice, currency, stock, reservedStock, lowStockThreshold, images[{url, thumbnailUrl, alt, isPrimary, sortOrder}], variants[{sku, color, storage, ram, price, discountPrice, stock, reservedStock}], warrantyMonths, ratingAverage, reviewCount, soldCount, isFeatured, isActive, seo{title, description, keywords}, timestamps`.
Virtuals: `effectivePrice`, `discountPercent`, `inStock`.
Indexes: text `(name, description, sku)`, `{category, isActive}`, `{brand, isActive}`, `{price}`, `{ratingAverage}`, `{soldCount}`, `{createdAt}`.

### Category / Brand
Category: `name, slug, description, image, icon, parent→Category, isActive, sortOrder`.
Brand: `name, slug, logo, description, isActive`.

### Cart (`Cart.js`)
`user (unique), items[{product, variantSku, quantity}], couponCode, shippingMethod`. Prices are **never persisted in the cart** — the cart view is resolved against live products on every read.

### Order (`Order.js`)
`user, orderNumber (EM-<ts>-<rand>, unique), items[{product, variantSku, variantLabel, name, image, sku, unitPrice, quantity, lineTotal}] (denormalized price snapshot), subtotal, discount, couponCode, shippingFee, tax, total, currency, paymentMethod, paymentStatus, status, statusHistory[{status, at, note}], shippingAddress, billingAddress, shippingMethod, trackingNumber, carrier, notes, idempotencyKey (unique+sparse per user), cancelReason, timestamps`.
Indexes: `{user, createdAt}`, `{status, createdAt}`, `{paymentStatus}`.

### Payment (`Payment.js`)
`order, user, provider (paymob|cod), providerOrderId, transactionId (unique sparse), amount (integer cents), currency, status (pending|processing|paid|failed|cancelled|refunded), callbackPayload, failureReason, hmacVerified, timestamps`. Duplicate webhook deliveries are detected via `transactionId` and processed-at-most-once semantics.

### Review (`Review.js`)
`user, product, order, rating (1–5), title, comment, images[], isVerifiedPurchase, status (pending|approved|rejected), helpfulVotes, voters[], timestamps`.
Unique compound index `{user, product}` prevents duplicates. Product `ratingAverage`/`reviewCount` are recomputed on approval transitions.

### Coupon (`Coupon.js`)
`code (unique uppercase), type (percentage|fixed), value, minOrderAmount, maxDiscount, usageLimit, usedCount, perUserLimit, startsAt, expiresAt, isActive`. Redemption counting is atomic (`$inc` with guard query) to prevent over-redemption under concurrency.

### InventoryTransaction (`InventoryTransaction.js`)
`product, variantSku, sku, type (adjust|reserve|release|commit|restock|sale|return), quantity (signed), stockAfter, reference, warehouse, actor, note, timestamps`. Reservations use atomic conditional updates (`stock - reservedStock >= qty`) so overselling is impossible.

### Notification / Banner / AuditLog
Notification: `user, title, message, type, isRead, metadata`.
Banner: `title, subtitle, image, target ("product:<slug>"|"category:<slug>"|"url:<...>"), placement (hero|promo|flash), sortOrder, isActive, startsAt, endsAt`.
AuditLog: `actor, action, resource, resourceId, metadata, ip, timestamps` (append-only).

## Integrity strategy

- **Stock**: reserve → commit/release lifecycle with atomic `findOneAndUpdate` guards; every movement journaled in `InventoryTransaction`.
- **Orders**: idempotency keys stop duplicate submissions; state machine (`domain/orderState.js`) forbids illegal transitions.
- **Payments**: webhook HMAC-SHA512 verification + transaction-ID dedup; state machine in `domain/paymentState.js`.
- **Money**: totals recomputed server-side from persisted products at checkout time (`domain/pricing.js`); client-sent prices are ignored.

## Seeding

`npm run seed` (script: `backend/scripts/seed.js`) loads 16 categories, 28 brands, 52 products with realistic specs/images, 7 users, sample orders, reviews and 4 coupons. Idempotent — wipes and re-creates seed collections.
