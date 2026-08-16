#!/usr/bin/env bash
set -euo pipefail

source_db=${1:?usage: migrate-payment-channels.sh SOURCE_DB TARGET_DB}
target_db=${2:?usage: migrate-payment-channels.sh SOURCE_DB TARGET_DB}

for path in "$source_db" "$target_db"; do
  [[ -f "$path" ]] || { echo "database not found: $path" >&2; exit 1; }
done

timestamp=$(date -u +%Y%m%dT%H%M%SZ)
backup="${target_db}.before-payment-migration-${timestamp}"
sqlite3 "$target_db" ".timeout 10000" ".backup '$backup'"

sqlite3 "$target_db" <<SQL
.timeout 10000
PRAGMA foreign_keys=ON;
ATTACH DATABASE '$source_db' AS source;
BEGIN IMMEDIATE;
INSERT INTO payment_channels (
  name, icon, provider_type, channel_type, interaction_mode, fee_rate, fixed_fee,
  min_amount, max_amount, hide_amount_out_range, payment_roles, member_levels,
  payment_types, config_json, is_active, sort_order, created_at, updated_at, deleted_at
)
SELECT name, icon, provider_type, channel_type, interaction_mode, fee_rate, fixed_fee,
       min_amount, max_amount, hide_amount_out_range, payment_roles, member_levels,
       payment_types, config_json, is_active, sort_order, created_at, updated_at, deleted_at
FROM source.payment_channels s
WHERE s.deleted_at IS NULL AND s.is_active = 1
  AND NOT EXISTS (
    SELECT 1 FROM payment_channels t
    WHERE t.provider_type=s.provider_type AND t.channel_type=s.channel_type
      AND t.name=s.name AND t.deleted_at IS NULL
  );
COMMIT;
DETACH DATABASE source;
SQL

echo "payment channels migrated; backup: $backup"
