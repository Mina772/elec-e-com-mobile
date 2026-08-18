#!/usr/bin/env bash
# ElectroMart — local development bootstrap.
# Starts MongoDB + the API (compose), seeds the database on first run.
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v docker >/dev/null 2>&1; then
  echo "docker is required for the local dev stack (or run MongoDB + 'npm run dev' manually)." >&2
  exit 1
fi

docker compose up -d

echo "Waiting for API to become healthy..."
for _ in $(seq 1 30); do
  if curl -fsS http://localhost:4000/health >/dev/null 2>&1; then
    echo "API is up: http://localhost:4000"
    break
  fi
  sleep 2
done

if [ "${SEED:-0}" = "1" ]; then
  echo "Seeding database..."
  docker compose exec api npm run seed
fi

echo
echo "Next steps:"
echo "  Customer app: cd mobile/customer_app && flutter create . --project-name electromart && flutter run"
echo "  Admin app:    cd mobile/admin_app && flutter create . --project-name electromart_admin && flutter run"
