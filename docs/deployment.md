# Deployment Guide

## Components

| Component | Artifact | Target |
|---|---|---|
| Backend API | Node.js 20+ (ES modules) | Docker / VPS / Render / Railway / Fly.io / AWS / GCP / Azure |
| Database | MongoDB 6+ | Atlas or self-hosted replica set |
| Customer app | Flutter (Android APK/AAB, iOS IPA) | Play Store / App Store |
| Admin app | Flutter | internal distribution (Firebase App Distribution / TestFlight) |

## Backend — Docker (recommended)

```bash
cd backend
# image build (multi-stage, non-root user, production deps only)
# docker build -t electromart-api .
# docker run -d -p 4000:4000 --env-file .env electromart-api
```

Local development stack (API + MongoDB) via the root compose file:

```bash
# docker compose up -d
```

The compose file provisions a `mongo:7` service with a named volume and the API
container with `NODE_ENV=development`. No secrets are baked into images — all
configuration flows through environment variables (see `backend/.env.example`).

## Backend — bare VPS

```bash
git clone <repo> && cd backend
npm ci --omit=dev
cp .env.example .env   # fill in real values
npm run seed           # first boot only
node src/server.js     # or: pm2 start src/server.js --name electromart-api
```

Recommended front proxy (nginx/caddy): TLS termination, HTTP/2, gzip/brotli,
`proxy_pass http://127.0.0.1:4000`. The app already sets security headers,
rate limits, and compression, but TLS must terminate at the proxy or platform.

### Production checklist

- [ ] `NODE_ENV=production`
- [ ] Strong distinct `JWT_ACCESS_SECRET` / `JWT_REFRESH_SECRET` (32+ random bytes)
- [ ] MongoDB with auth enabled + network-restricted (or Atlas)
- [ ] Paymob live credentials + dashboard callback URL set to `https://<domain>/api/v1/payments/webhooks/paymob`
- [ ] `CORS_ORIGINS` restricted to real origins
- [ ] Persistent volume (or object storage) for `uploads/`
- [ ] Log shipping for structured JSON logs (stdout)
- [ ] Health endpoint `GET /health` wired to platform health checks
- [ ] Backups: `mongodump` schedule or Atlas continuous backup

## PaaS quick notes

- **Render/Railway/Fly.io**: point at `backend/`, build `npm ci`, start
  `node src/server.js`, add env vars from `.env.example`, attach managed Mongo
  (Atlas) via `MONGODB_URI`.
- **AWS/GCP/Azure**: run the Docker image on ECS/Cloud Run/Container Apps;
  store secrets in the platform secret manager.

## Flutter apps

Both apps ship as pure Dart/Flutter source (`lib/`, `test/`, `pubspec.yaml`).
Generate platform folders once, then build:

```bash
cd mobile/customer_app          # same for mobile/admin_app
flutter create . --project-name electromart   # electromart_admin for the admin app
flutter pub get
flutter test

# point the app at your API (defaults to http://10.0.2.2:4000/api/v1 for Android emulator)
flutter run --dart-define=API_BASE_URL=https://api.yourdomain.com/api/v1

# release builds
flutter build appbundle --release --dart-define=API_BASE_URL=https://api.yourdomain.com/api/v1
flutter build ipa --release --dart-define=API_BASE_URL=https://api.yourdomain.com/api/v1
```

Android release signing: create a keystore, reference it from
`android/key.properties` (never commit it). iOS: configure signing in Xcode.

## Zero-downtime & scaling

- The API is stateless (JWT + Mongo-backed sessions) — scale horizontally
  behind a load balancer.
- Uploads should move to S3/GCS/Cloudinary in multi-instance deployments
  (upload service is isolated in `src/services/uploadService.js` for this).
- Add Redis for response caching / rate-limit state when scaling beyond a
  single node (limiter is pluggable).

## Rollback

Docker images are immutable — tag by git SHA and roll back by redeploying the
previous tag. Database migrations are additive (Mongoose schemas tolerate
missing fields), so old code runs safely against newer documents.
