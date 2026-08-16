PRAGMA foreign_keys=ON;
BEGIN IMMEDIATE;

INSERT OR IGNORE INTO categories (slug, name_json, sort_order, is_active, created_at)
VALUES
  ('api-balance', '{"zh-CN":"余额充值","en":"API Balance"}', 10, 1, CURRENT_TIMESTAMP),
  ('api-subscription', '{"zh-CN":"月卡套餐","en":"Subscriptions"}', 20, 1, CURRENT_TIMESTAMP);

CREATE TEMP TABLE seed_products (
  category_slug TEXT, slug TEXT, title TEXT, description TEXT,
  price NUMERIC, sku_code TEXT, sort_order INTEGER
);
INSERT INTO seed_products VALUES
  ('api-balance','api-balance-5','余额充值 $5（体验装）','兑换后增加 5 USD API 调用余额',1,'BALANCE-5',10),
  ('api-balance','api-balance-20','余额充值 $20','兑换后增加 20 USD API 调用余额',20,'BALANCE-20',20),
  ('api-balance','api-balance-50','余额充值 $50','兑换后增加 50 USD API 调用余额',50,'BALANCE-50',30),
  ('api-balance','api-balance-100','余额充值 $100','兑换后增加 100 USD API 调用余额',100,'BALANCE-100',40),
  ('api-balance','api-balance-500','余额充值 $500','兑换后增加 500 USD API 调用余额',500,'BALANCE-500',50),
  ('api-balance','api-balance-1000','余额充值 $1000','兑换后增加 1000 USD API 调用余额',1000,'BALANCE-1000',60),
  ('api-balance','api-balance-5000','余额充值 $5000','兑换后增加 5000 USD API 调用余额',5000,'BALANCE-5000',70),
  ('api-balance','api-balance-10000','余额充值 $10000','兑换后增加 10000 USD API 调用余额',10000,'BALANCE-10000',80),
  ('api-subscription','api-plan-starter','入门版 — 15美金/天','每日 15 USD 调用额度，30 天有效',228,'PLAN-STARTER',110),
  ('api-subscription','api-plan-lite','轻量版 — 30美金/天','每日 30 USD 调用额度，30 天有效',438,'PLAN-LITE',120),
  ('api-subscription','api-plan-standard','标准版 — 50美金/天','每日 50 USD 调用额度，30 天有效',728,'PLAN-STANDARD',130),
  ('api-subscription','api-plan-premium','高级版 — 120美金/天','每日 120 USD 调用额度，30 天有效',1728,'PLAN-PREMIUM',140);

INSERT INTO products (
  category_id, slug, title_json, description_json, content_json, instructions_json,
  price_amount, purchase_type, min_purchase_quantity, max_purchase_quantity,
  stock_display_mode, fulfillment_type, is_active, sort_order, created_at, updated_at
)
SELECT c.id, s.slug, json_object('zh-CN',s.title,'en',s.title),
       json_object('zh-CN',s.description,'en',s.description),
       json_object('zh-CN',s.description,'en',s.description),
       json_object('zh-CN','付款后自动发放兑换码，请前往中转站兑换页面使用。','en','A redeem code is delivered automatically after payment.'),
       s.price, 'guest', 1, 10, 'exact', 'auto', 1, s.sort_order, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
FROM seed_products s JOIN categories c ON c.slug=s.category_slug
WHERE NOT EXISTS (SELECT 1 FROM products p WHERE p.slug=s.slug AND p.deleted_at IS NULL);

INSERT INTO product_skus (product_id, sku_code, spec_values_json, price_amount, is_active, sort_order, created_at, updated_at)
SELECT p.id, s.sku_code, '{}', s.price, 1, 0, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
FROM seed_products s JOIN products p ON p.slug=s.slug AND p.deleted_at IS NULL
WHERE NOT EXISTS (SELECT 1 FROM product_skus ps WHERE ps.product_id=p.id AND ps.sku_code=s.sku_code AND ps.deleted_at IS NULL);

DROP TABLE seed_products;
COMMIT;
