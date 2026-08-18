# Architecture

## System overview

```
┌──────────────────┐      ┌──────────────────┐
│  Customer App     │      │  Admin App        │
│  Flutter/Riverpod │      │  Flutter/Riverpod │
└────────┬─────────┘      └────────┬─────────┘
         │  HTTPS (JSON, /api/v1)   │
         ▼                          ▼
┌──────────────────────────────────────────────┐
│  Express REST API (Node.js, ES modules, JS)  │
│  routes → controllers → services → models    │
│  middleware: auth · rbac · validate · audit  │
│  domain: pricing · coupons · state machines  │
│  integrations: payment provider abstraction  │
└────────┬─────────────────────────┬──────────┘
         ▼                         ▼
     MongoDB                 Paymob Accept
   (Mongoose ODM)         (HMAC-verified webhooks)
```

## Backend layering (`backend/src/`)

| Layer | Directory | Responsibility |
|---|---|---|
| Config | `config/` | env parsing (fail-fast), DB connection, structured logger |
| Domain | `domain/` | **pure functions** — money rounding, pricing/tax/shipping, coupon rules, order & payment state machines. Zero I/O, fully unit-tested |
| Models | `models/` | 16 Mongoose schemas with indexes and invariants |
| Services | `services/` | business orchestration: auth (refresh-token rotation), cart, orders (idempotent creation, atomic stock reservation), payments, inventory, analytics, reviews, notifications |
| Controllers | `controllers/` | thin HTTP adapters → consistent response envelope |
| Routes | `routes/v1/` | versioned wiring + per-route validation, RBAC, audit |
| Middleware | `middleware/` | JWT auth, permission checks, request validation/sanitization, security headers, rate limits, central error handler, audit trail |
| Integrations | `integrations/` | `paymentProvider.js` abstraction; Paymob implementation behind it — new providers plug in without touching order logic |

### Key guarantees

- **Server-authoritative pricing** — client never sends prices; totals recomputed from DB on every cart/order operation.
- **No overselling** — stock reserved with atomic `$inc` + filter guards; rolled back on failure/cancellation.
- **Idempotent checkout** — `X-Idempotency-Key` header dedupes order creation; duplicate Paymob webhooks are ignored via transaction-reference uniqueness.
- **State machines** — order (`pending → … → delivered`, plus `cancelled`/`returned`) and payment transitions are validated centrally; illegal transitions are rejected.
- **RBAC** — roles `customer, support, inventory_manager, manager, admin` map to granular permissions enforced in middleware; Flutter menus are convenience only.
- **Audit trail** — sensitive admin mutations record actor, action, resource, metadata (never secrets).

## Flutter apps

Both apps use **Riverpod** + **go_router** with a feature-first structure:

```
lib/
├── core/        # config, theme/design tokens, Dio client (single-flight
│                # token refresh), models, shared widgets, router
└── features/    # auth, catalog, cart, checkout, orders, wishlist,
                 # profile, notifications … each = repository + providers + UI
```

- **Customer app**: Material 3 design system (light/dark/system, persisted), EN/AR l10n scaffolding (RTL-ready), skeleton loaders, offline/error/empty states, infinite-scroll catalogs with fully server-side filtering, Paymob WebView checkout that trusts only server-side payment status polling.
- **Admin app**: staff-gated login, role-aware navigation drawer, dashboard with fl_chart analytics, full CRUD for products/catalog/coupons, order status management honouring the backend state machine, inventory adjustments, review moderation, customer management.

## Cross-cutting decisions

- **JavaScript only** on the backend (no TypeScript) per project constraint; JSDoc used where types aid maintenance.
- **Currency** configurable (`DEFAULT_CURRENCY`, default EGP); all money handled in integer-safe rounding helpers (`domain/money.js`).
- **API versioning** under `/api/v1` so breaking changes ship as `/api/v2`.
- **Uploads** stored on disk behind `/uploads` (swappable for S3/Cloudinary by replacing `uploadRoutes.js` storage adapter); images never stored in MongoDB.
