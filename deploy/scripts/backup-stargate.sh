#!/usr/bin/env bash
set -euo pipefail

deploy_dir=${STARGATE_DEPLOY_DIR:-/opt/stargate/deploy}
backup_root=${STARGATE_BACKUP_DIR:-/var/backups/stargate}
retention_days=${STARGATE_BACKUP_RETENTION_DAYS:-14}
timestamp=$(date -u +%Y%m%dT%H%M%SZ)
destination="$backup_root/$timestamp"

mkdir -p "$destination"
chmod 700 "$backup_root" "$destination"

cd "$deploy_dir"
docker exec stargate-postgres pg_dump -U sub2api -d sub2api -Fc > "$destination/sub2api.dump"
sqlite3 /var/lib/docker/volumes/deploy_dujiao_data/_data/dujiao.db \
  ".timeout 10000" ".backup '$destination/dujiao.db'"
install -m 600 .env "$destination/stargate.env"
install -m 600 dujiao-config.yml "$destination/dujiao-config.yml"
install -m 644 docker-compose.public.yml "$destination/docker-compose.public.yml"
install -m 644 stargate.public.caddy "$destination/stargate.public.caddy"

sha256sum "$destination"/* > "$destination/SHA256SUMS"
find "$backup_root" -mindepth 1 -maxdepth 1 -type d -mtime "+$retention_days" -exec rm -rf -- {} +
