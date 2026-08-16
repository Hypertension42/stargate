#!/usr/bin/env bash
set -euo pipefail

API_URL="${API_URL:-https://stargate.tiancexai.com}"
SHOP_URL="${SHOP_URL:-https://stargate-shop.tiancexai.com}"
ADMIN_URL="${ADMIN_URL:-https://stargate-admin.tiancexai.com}"

for url in "$API_URL" "$SHOP_URL" "$ADMIN_URL" "$SHOP_URL/health"; do
  code="$(curl --fail --silent --show-error --location --output /dev/null --write-out '%{http_code}' "$url")"
  [[ "$code" == "200" ]] || { echo "FAIL $url ($code)" >&2; exit 1; }
  echo "OK   $url ($code)"
done

if command -v docker >/dev/null 2>&1; then
  unhealthy="$(docker ps --filter 'name=stargate-' --filter 'health=unhealthy' --format '{{.Names}}')"
  [[ -z "$unhealthy" ]] || { echo "Unhealthy containers: $unhealthy" >&2; exit 1; }
fi
