#!/usr/bin/env bash
# Smoke-test a running instance. Usage:
#   BASE_URL=http://127.0.0.1:8000 ./scripts/smoke-test.sh
set -euo pipefail

BASE_URL="${BASE_URL:-http://127.0.0.1:8000}"

check() {
  local path="$1"
  echo "GET ${BASE_URL}${path}"
  curl --fail --silent --show-error "${BASE_URL}${path}"
  echo
}

check "/healthz"
check "/readyz"
check "/version"
check "/items"

echo "Checking /metrics exposes Prometheus data"
curl --fail --silent "${BASE_URL}/metrics" | grep -q "http_requests_total"

echo "Smoke test passed."
