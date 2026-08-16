#!/usr/bin/env bash
set -euo pipefail

source_db=${1:?usage: configure-shop-settings.sh SOURCE_DB TARGET_DB}
target_db=${2:?usage: configure-shop-settings.sh SOURCE_DB TARGET_DB}

timestamp=$(date -u +%Y%m%dT%H%M%SZ)
sqlite3 "$target_db" ".timeout 10000" ".backup '${target_db}.before-settings-${timestamp}'"

sqlite3 "$target_db" <<SQL
.timeout 10000
ATTACH DATABASE '$source_db' AS source;
BEGIN IMMEDIATE;
INSERT OR REPLACE INTO settings(key,value_json)
SELECT key,value_json FROM source.settings
WHERE key IN (
  'smtp_config','captcha_config','registration_config','order_config',
  'order_risk_control_config','notification_center_config'
);
INSERT OR REPLACE INTO settings(key,value_json)
SELECT 'wallet_config', json_object(
  'wallet_only_payment', json('false'),
  'recharge_channel_ids', json_group_array(id)
)
FROM payment_channels WHERE deleted_at IS NULL AND is_active=1;
INSERT OR REPLACE INTO settings(key,value_json)
SELECT 'site_config', json_set(
  value_json,
  '$.brand.site_name','Stargate AI',
  '$.brand.site_url','https://stargate-shop.tiancexai.com',
  '$.brand.site_description.zh-CN','AI API 调用余额、套餐与兑换码服务',
  '$.brand.site_description.en-US','AI API credits, subscriptions, and redeem codes',
  '$.about.hero.title.zh-CN','Stargate AI API 商城',
  '$.about.hero.title.en-US','Stargate AI API Store',
  '$.about.hero.subtitle.zh-CN','购买 API 调用余额与月卡套餐，付款后自动发放兑换码',
  '$.about.hero.subtitle.en-US','Purchase API credits and subscriptions with automatic redeem-code delivery',
  '$.about.introduction.zh-CN','本站销售 Stargate AI API 调用余额与订阅套餐。付款后自动发放兑换码，请前往中转站兑换。请勿提交第三方账号密码、Cookie 或会话令牌。',
  '$.about.introduction.en-US','This store sells Stargate AI API credits and subscription plans. Redeem codes are delivered automatically after payment.',
  '$.seo.title.zh-CN','Stargate AI｜API 余额与月卡套餐',
  '$.seo.title.en-US','Stargate AI | API Credits and Subscriptions',
  '$.seo.description.zh-CN','购买 Stargate AI API 调用余额、月卡套餐与兑换码。',
  '$.seo.description.en-US','Purchase Stargate AI API credits, subscriptions, and redeem codes.'
) FROM source.settings WHERE key='site_config';
COMMIT;
DETACH DATABASE source;
SQL

echo "shop registration, SMTP, risk control, wallet, and site settings configured"
