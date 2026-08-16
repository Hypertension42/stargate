#!/usr/bin/env bash
set -euo pipefail

deploy_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
env_file="${1:-$deploy_dir/.env}"
output_file="${2:-$deploy_dir/dujiao-config.yml}"

set -a
# shellcheck disable=SC1090
source "$env_file"
set +a

required=(DUJIAO_SECRET_KEY DUJIAO_JWT_SECRET DUJIAO_USER_JWT_SECRET DUJIAO_ADMIN_PASSWORD REDIS_PASSWORD)
for name in "${required[@]}"; do
  if [[ -z "${!name:-}" ]]; then
    echo "missing required variable: $name" >&2
    exit 1
  fi
done

umask 077
cp "$deploy_dir/dujiao-config.template.yml" "$output_file"
sed -i.bak \
  -e "s/DUJIAO_SECRET_KEY_PLACEHOLDER/$DUJIAO_SECRET_KEY/g" \
  -e "s/DUJIAO_JWT_SECRET_PLACEHOLDER/$DUJIAO_JWT_SECRET/g" \
  -e "s/DUJIAO_USER_JWT_SECRET_PLACEHOLDER/$DUJIAO_USER_JWT_SECRET/g" \
  -e "s/DUJIAO_ADMIN_USERNAME_PLACEHOLDER/${DUJIAO_ADMIN_USERNAME:-admin}/g" \
  -e "s/DUJIAO_ADMIN_PASSWORD_PLACEHOLDER/$DUJIAO_ADMIN_PASSWORD/g" \
  -e "s/REDIS_PASSWORD_PLACEHOLDER/$REDIS_PASSWORD/g" \
  "$output_file"
rm -f "$output_file.bak"
chmod 600 "$output_file"
