#!/usr/bin/env bash
set -euo pipefail

count_per_product=${1:-20}
shop_db=${STARGATE_SHOP_DB:-/var/lib/docker/volumes/deploy_dujiao_data/_data/dujiao.db}
[[ "$count_per_product" =~ ^[1-9][0-9]*$ ]] || { echo "count must be a positive integer" >&2; exit 1; }
[[ -f "$shop_db" ]] || { echo "shop database not found: $shop_db" >&2; exit 1; }

work_dir=$(mktemp -d)
chmod 700 "$work_dir"
trap 'rm -rf "$work_dir"' EXIT
sub2api_sql="$work_dir/sub2api.sql"
shop_sql="$work_dir/shop.sql"
touch "$sub2api_sql" "$shop_sql"
chmod 600 "$sub2api_sql" "$shop_sql"

printf 'BEGIN;\n' > "$sub2api_sql"
printf '.timeout 10000\nPRAGMA foreign_keys=ON;\nBEGIN IMMEDIATE;\n' > "$shop_sql"

seed_product() {
  local slug=$1 type=$2 value=$3 group_name=${4:-}
  local product_id sku_id batch_no group_sql code
  product_id=$(sqlite3 "$shop_db" "select id from products where slug='$slug' and deleted_at is null limit 1")
  sku_id=$(sqlite3 "$shop_db" "select id from product_skus where product_id=$product_id and deleted_at is null order by id limit 1")
  [[ -n "$product_id" && -n "$sku_id" ]] || { echo "missing product or SKU: $slug" >&2; exit 1; }
  batch_no="STG-${slug}-$(date -u +%Y%m%d%H%M%S)-$(openssl rand -hex 3)"
  printf "INSERT INTO card_secret_batches(product_id,sku_id,batch_no,source,total_count,note,created_at,updated_at) VALUES(%s,%s,'%s','sub2api',%s,'Generated with matching Sub2API redeem codes',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP);\n" "$product_id" "$sku_id" "$batch_no" "$count_per_product" >> "$shop_sql"
  if [[ -n "$group_name" ]]; then
    group_sql="(SELECT id FROM groups WHERE name='$group_name' AND deleted_at IS NULL LIMIT 1)"
  else
    group_sql="NULL"
  fi
  for ((i=0; i<count_per_product; i++)); do
    code="STG-$(openssl rand -hex 14 | tr '[:lower:]' '[:upper:]')"
    printf "INSERT INTO redeem_codes(code,type,value,status,notes,group_id,validity_days) VALUES('%s','%s',%s,'unused','Shop inventory: %s',%s,30) ON CONFLICT(code) DO NOTHING;\n" "$code" "$type" "$value" "$slug" "$group_sql" >> "$sub2api_sql"
    printf "INSERT INTO card_secrets(product_id,sku_id,batch_id,secret,status,created_at,updated_at) VALUES(%s,%s,(SELECT id FROM card_secret_batches WHERE batch_no='%s'),'%s','available',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP);\n" "$product_id" "$sku_id" "$batch_no" "$code" >> "$shop_sql"
  done
}

seed_product api-balance-5 balance 5
seed_product api-balance-20 balance 20
seed_product api-balance-50 balance 50
seed_product api-balance-100 balance 100
seed_product api-balance-500 balance 500
seed_product api-balance-1000 balance 1000
seed_product api-balance-5000 balance 5000
seed_product api-balance-10000 balance 10000
seed_product api-plan-starter subscription 0 '入门版｜15美金/天｜月卡'
seed_product api-plan-lite subscription 0 '轻量版｜30美金/天｜月卡'
seed_product api-plan-standard subscription 0 '标准版⭐｜50美金/天｜月卡'
seed_product api-plan-premium subscription 0 '高级版👑｜120美金/天｜月卡'

printf 'COMMIT;\n' >> "$sub2api_sql"
printf 'COMMIT;\n' >> "$shop_sql"

docker exec -i stargate-postgres psql -v ON_ERROR_STOP=1 -U sub2api -d sub2api < "$sub2api_sql" >/dev/null
sqlite3 "$shop_db" < "$shop_sql"
echo "created $((count_per_product * 12)) matching Sub2API/shop redeem codes"
