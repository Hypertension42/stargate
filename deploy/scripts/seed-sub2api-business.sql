BEGIN;

INSERT INTO groups (name, description, rate_multiplier, platform, subscription_type, daily_limit_usd, default_validity_days, sort_order)
SELECT v.name, v.description, v.multiplier, 'anthropic', v.subscription_type, v.daily_limit, 30, v.sort_order
FROM (VALUES
  ('lite-claude(性价比选择)', '默认按量计费分组', 1.0::numeric, 'standard', NULL::numeric, 10),
  ('pro-claude(稳定推荐)', '稳定线路按量计费分组', 1.0, 'standard', NULL, 20),
  ('入门版｜15美金/天｜月卡', '每日额度 15 USD，30 天', 1.0, 'subscription', 15, 110),
  ('轻量版｜30美金/天｜月卡', '每日额度 30 USD，30 天', 1.0, 'subscription', 30, 120),
  ('标准版⭐｜50美金/天｜月卡', '每日额度 50 USD，30 天', 1.0, 'subscription', 50, 130),
  ('高级版👑｜120美金/天｜月卡', '每日额度 120 USD，30 天', 1.0, 'subscription', 120, 140)
) AS v(name, description, multiplier, subscription_type, daily_limit, sort_order)
WHERE NOT EXISTS (SELECT 1 FROM groups g WHERE g.name = v.name AND g.deleted_at IS NULL);

INSERT INTO subscription_plans (group_id, name, description, price, original_price, validity_days, validity_unit, features, product_name, for_sale, sort_order, currency)
SELECT g.id, v.plan_name, v.description, v.price, NULL, 30, 'day', v.features, v.product_name, true, v.sort_order, 'CNY'
FROM (VALUES
  ('入门版｜15美金/天｜月卡', '入门版', '每日 15 USD 调用额度', 228::numeric, '15 USD/天；30 天有效', '入门版月卡', 10),
  ('轻量版｜30美金/天｜月卡', '轻量版', '每日 30 USD 调用额度', 438::numeric, '30 USD/天；30 天有效', '轻量版月卡', 20),
  ('标准版⭐｜50美金/天｜月卡', '标准版', '每日 50 USD 调用额度', 728::numeric, '50 USD/天；30 天有效', '标准版月卡', 30),
  ('高级版👑｜120美金/天｜月卡', '高级版', '每日 120 USD 调用额度', 1728::numeric, '120 USD/天；30 天有效', '高级版月卡', 40)
) AS v(group_name, plan_name, description, price, features, product_name, sort_order)
JOIN groups g ON g.name = v.group_name AND g.deleted_at IS NULL
WHERE NOT EXISTS (SELECT 1 FROM subscription_plans p WHERE p.name = v.plan_name);

INSERT INTO settings (key, value, updated_at) VALUES
  ('auth_source_default_email_balance', '5', now()),
  ('auth_source_default_email_concurrency', '5', now()),
  ('auth_source_default_email_grant_on_signup', 'true', now()),
  ('registration_enabled', 'true', now()),
  ('email_verify_enabled', 'false', now()),
  ('password_reset_enabled', 'false', now()),
  ('totp_enabled', 'true', now()),
  ('site_name', 'Stargate AI', now()),
  ('site_subtitle', '商业化 AI API 聚合网关', now()),
  ('api_base_url', 'https://stargate.tiancexai.com', now()),
  ('contact_info', '请通过天策 AI 商城售后入口联系我们', now()),
  ('purchase_subscription_enabled', 'true', now()),
  ('purchase_subscription_url', 'https://stargate-shop.tiancexai.com', now()),
  ('affiliate_enabled', 'true', now()),
  ('available_channels_enabled', 'true', now()),
  ('model_plaza_enabled', 'true', now()),
  ('model_plaza_require_auth', 'false', now()),
  ('risk_control_enabled', 'true', now())
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now();

COMMIT;
