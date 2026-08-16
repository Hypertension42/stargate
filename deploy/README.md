# Stargate — 部署指南

## 架构概览

```
Internet
    │
    ▼
┌──────────────────────┐
│  Nginx (80/443)       │  反向代理 + SSL 卸载
│  underscores_in_headers on  ← 关键！
└──┬────────────┬──────┘
   │            │
   ▼            ▼
┌──────────┐ ┌──────────────┐
│ Sub2API  │ │ Dujiao-Next  │
│ :8080    │ │ :8080        │
│ 中转网关  │ │ 分佣发卡 API  │
└──┬───┬───┘ └──────┬───────┘
   │   │            │
   ▼   ▼            ▼
┌──────┐ ┌──────┐ ┌──────┐
│PostgreSQL│Redis│ │SQLite│
│ :5432   │:6379 │ │(文件) │
└──────────┘ └──────┘ └──────┘
```

## 前置要求

- Linux 服务器（Ubuntu 22.04+ / Debian 12+）
- Docker 20.10+ + Docker Compose v2+
- 3 个域名（API、商店、管理后台），指向服务器 IP
- 4C8G 内存起步，推荐 8C16G

## 快速开始

当前公网模板使用 `docker-compose.public.yml` 与 `stargate.public.caddy`。迁移、备份和上线闸门见 `../docs/production-migration.md`。

```bash
# 1. 克隆仓库
git clone https://github.com/Hypertension42/stargate.git
cd stargate/deploy

# 2. 运行初始化脚本
chmod +x scripts/init.sh
./scripts/init.sh

# 3. 编辑 .env 和 Nginx 配置中的域名
nano .env
nano nginx/sites-enabled/api.conf
nano nginx/sites-enabled/shop.conf

# 4. 放入 Dujiao-Next 源码（用于 Docker build）
mkdir -p ../shop/api
# git clone https://github.com/dujiao-next/dujiao-next.git ../shop/api

# 5. 启动
docker compose up -d

# 6. 查看日志
docker compose logs -f
```

## 服务列表

| 服务 | 容器名 | 端口 | 说明 |
|------|--------|------|------|
| nginx | stargate-nginx | 80, 443 | 反向代理入口 |
| sub2api | stargate-api | 8080 | AI 中转网关 |
| dujiao-api | stargate-shop-api | 8080 | 分佣发卡 API |
| postgres | stargate-postgres | 5432 (内网) | 网关数据库 |
| redis | stargate-redis | 6379 (内网) | 缓存 + 任务队列 |

## 数据目录

| 路径 | 内容 |
|------|------|
| `sub2api_data/` | 网关配置 + 上传文件 |
| `postgres_data/` | 用户/订单/日志数据 |
| `redis_data/` | Redis AOF 持久化 |
| `dujiao_data/` | 商店 SQLite 数据库 |
| `dujiao_uploads/` | 商品图片上传 |

## SSL 配置（正式上线）

1. 安装 acme.sh: `curl https://get.acme.sh | sh`
2. 签发证书:
   ```bash
   acme.sh --issue -d api.your-domain.com --nginx
   acme.sh --issue -d shop.your-domain.com --nginx
   ```
3. 取消 `nginx/sites-enabled/*.conf` 中 SSL 的注释
4. 重启: `docker compose restart nginx`

## ⚠️ 关键配置提醒

1. **`underscores_in_headers on`** — Nginx 必须开启，否则 `session_id` 等带下划线的 Header 会被丢弃，粘性会话失效
2. **`JWT_SECRET`** — 必须固定值，否则容器重启后所有用户登录态丢失
3. **`TOTP_ENCRYPTION_KEY`** — 必须固定值，否则重启后 2FA 失效
4. **PostgreSQL `PGDATA`** — 已显式设置为挂载目录，确保数据不丢
