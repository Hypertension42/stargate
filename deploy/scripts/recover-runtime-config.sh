#!/usr/bin/env bash
set -euo pipefail

deploy_dir=${1:-/opt/stargate/deploy}
cd "$deploy_dir"
umask 077

docker exec stargate-shop-api cat /app/config.yml > dujiao-config.yml

get_api_env() {
  docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' stargate-api \
    | sed -n "s/^$1=//p" | head -1
}
get_config_value() {
  local section=$1 key=$2
  awk -v section="$section" -v key="$key" '
    $0 == section ":" { active=1; next }
    active && /^[^[:space:]]/ { exit }
    active && $1 == key ":" { sub(/^[^:]*:[[:space:]]*/, ""); gsub(/^"|"$/, ""); print; exit }
  ' dujiao-config.yml
}

postgres_user=$(get_api_env DATABASE_USER)
postgres_password=$(get_api_env DATABASE_PASSWORD)
postgres_db=$(get_api_env DATABASE_DBNAME)
redis_password=$(get_api_env REDIS_PASSWORD)
admin_email=$(get_api_env ADMIN_EMAIL)
admin_password=$(get_api_env ADMIN_PASSWORD)
jwt_secret=$(get_api_env JWT_SECRET)
totp_key=$(get_api_env TOTP_ENCRYPTION_KEY)
dujiao_secret=$(get_config_value app secret_key)
dujiao_jwt=$(get_config_value jwt secret)
dujiao_user_jwt=$(get_config_value user_jwt secret)
dujiao_admin_user=$(get_config_value bootstrap default_admin_username)
dujiao_admin_password=$(get_config_value bootstrap default_admin_password)

cat > .env <<EOF
POSTGRES_USER=$postgres_user
POSTGRES_PASSWORD=$postgres_password
POSTGRES_DB=$postgres_db
REDIS_PASSWORD=$redis_password
ADMIN_EMAIL=$admin_email
ADMIN_PASSWORD=$admin_password
JWT_SECRET=$jwt_secret
TOTP_ENCRYPTION_KEY=$totp_key
DUJIAO_SECRET_KEY=$dujiao_secret
DUJIAO_JWT_SECRET=$dujiao_jwt
DUJIAO_USER_JWT_SECRET=$dujiao_user_jwt
DUJIAO_ADMIN_USERNAME=$dujiao_admin_user
DUJIAO_ADMIN_PASSWORD=$dujiao_admin_password
EOF

chmod 600 .env dujiao-config.yml
test -s .env
test -s dujiao-config.yml
echo "recovered server-only configuration"
