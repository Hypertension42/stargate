#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR="${1:-}"
DEPLOY_DIR="${DEPLOY_DIR:-/opt/stargate/deploy}"
[[ -n "$BACKUP_DIR" && -d "$BACKUP_DIR" ]] || { echo "Usage: $0 /var/backups/stargate/<timestamp>" >&2; exit 2; }
[[ -f "$BACKUP_DIR/SHA256SUMS" ]] || { echo "Missing SHA256SUMS" >&2; exit 2; }

cd "$BACKUP_DIR"
sha256sum --check SHA256SUMS
cd "$DEPLOY_DIR"

read -r -p "Restore Stargate from $BACKUP_DIR? Type RESTORE: " answer
[[ "$answer" == "RESTORE" ]] || { echo "Cancelled"; exit 1; }

docker compose -f docker-compose.public.yml stop sub2api dujiao-api
if [[ -f "$BACKUP_DIR/postgres.sql.gz" ]]; then
  gunzip -c "$BACKUP_DIR/postgres.sql.gz" | docker exec -i stargate-postgres psql -U "$(grep '^POSTGRES_USER=' .env | cut -d= -f2-)" "$(grep '^POSTGRES_DB=' .env | cut -d= -f2-)"
fi
if [[ -f "$BACKUP_DIR/dujiao.db" ]]; then
  dujiao_volume="$(docker inspect stargate-shop-api --format '{{range .Mounts}}{{if eq .Destination "/app/db"}}{{.Name}}{{end}}{{end}}')"
  [[ -n "$dujiao_volume" ]] || { echo "Cannot resolve Dujiao data volume" >&2; exit 1; }
  docker run --rm -v "$dujiao_volume:/data" -v "$BACKUP_DIR:/backup:ro" alpine sh -c 'cp /backup/dujiao.db /data/dujiao.db'
fi
docker compose -f docker-compose.public.yml up -d
"$DEPLOY_DIR/scripts/smoke-test-public.sh"
