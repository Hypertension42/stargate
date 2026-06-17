# Stargate — AI 大模型中转站

全栈商业化 AI API 聚合网关平台。统一接入多种大模型 API，提供计费、限流、分佣发卡等完整商业运营能力。

## 项目结构

```
stargate/
├── deploy/                       # 部署配置 (Docker Compose + Nginx)
│   ├── docker-compose.yml        # 生产环境完整编排
│   ├── docker-compose.local.yml  # 本地开发 (仅 PG+Redis+网关)
│   ├── .env.example              # 环境变量模板
│   ├── nginx/                    # Nginx 主配置 + 站点配置
│   ├── scripts/
│   │   ├── init.sh               # 一键初始化脚本
│   │   └── sync-redeem-codes.sh  # 卡密同步脚本
│   └── dujiao-config.template.yml
├── shop/                         # 分佣发卡系统 (Dujiao-Next)
│   ├── api/                      # Go 后端 (Gin + GORM)
│   ├── admin/                    # Vue 3 管理后台 (Vite + Tailwind)
│   └── user/                     # Vue 3 用户商店 (Vite + Pinia)
└── docs/                         # 文档与调研报告
```

## 架构概览

```
Internet
    │
    ▼
┌────────────────────────────────────────┐
│  Nginx (80/443)                         │  反向代理 + SSL 卸载
│  underscores_in_headers on  ← 关键！   │
└──────┬────────────────────┬────────────┘
       │                    │
       ▼                    ▼
┌──────────────┐  ┌──────────────────┐
│ Sub2API      │  │ Dujiao-Next      │
│ :8080        │  │ :8080            │
│ AI 中转网关  │  │ 分佣发卡 API     │
└──┬───────┬───┘  └────────┬─────────┘
   │       │               │
   ▼       ▼               ▼
┌─────────┐ ┌─────────┐ ┌─────────┐
│PostgreSQL│ │  Redis  │ │ SQLite  │
│ :5432    │ │ :6379   │ │ (文件)  │
└──────────┘ └─────────┘ └─────────┘
```

## 技术栈

| 模块 | 技术 |
|------|------|
| AI 中转网关 | Go + PostgreSQL + Redis (Sub2API) |
| 发卡后端 | Go + Gin + GORM + SQLite |
| 管理后台 | Vue 3 + TypeScript + Vite + Tailwind CSS |
| 用户商店 | Vue 3 + TypeScript + Vite + Pinia + Tailwind CSS |
| 部署 | Docker Compose + Nginx |
| 支付 | 支付宝 / 微信支付 / Stripe (后台配置) |

---

## 一、本地开发

### 前置要求

- **macOS** 或 Linux
- **Docker Desktop** 20.10+ (含 Docker Compose v2)
- **Go** 1.23+ (开发后端)
- **Node.js** 20+ + **pnpm** (开发前端)

### 1. 启动基础设施 (PostgreSQL + Redis + Sub2API 网关)

```bash
cd deploy

# 首次使用: 复制并编辑环境变量
cp .env.example .env
# 至少填入 POSTGRES_PASSWORD

# 启动
docker compose -f docker-compose.local.yml up -d
```

### 2. 启动发卡后端 (裸进程)

```bash
cd shop/api

# 首次使用: 复制并编辑配置
cp config.yml.example config.yml
# 编辑 config.yml 填入密钥

# 编译或直接运行已有二进制
go run ./cmd/server
# 或
./dujiao-api
```

### 3. 启动前端 (Vite dev server)

```bash
# 管理后台 (端口 5174)
cd shop/admin
pnpm install
pnpm dev

# 用户商店 (端口 5173)
cd shop/user
pnpm install
pnpm dev
```

### 本地端口一览

| 服务 | 端口 | 访问地址 |
|------|------|---------|
| Sub2API 网关 | 8080 | http://localhost:8080 |
| Dujiao 商店 API | 8081 | http://localhost:8081/health |
| 管理后台 (dev) | 5174 | http://localhost:5174 |
| 用户商店 (dev) | 5173 | http://localhost:5173 |
| PostgreSQL | 5432 | localhost:5432 |
| Redis | 6379 | localhost:6379 |

### 本地默认账号

| 系统 | 用户名 | 密码 | 说明 |
|------|--------|------|------|
| Sub2API 网关 | `admin@your-domain.com` | `12345678` | 开发环境统一口令 |
| Dujiao 管理后台 | `admin` | `12345678` | 通过 `shop/api/config.yml` 配置 |
| Dujiao 用户商店 | 自行注册 | - | POST `/api/v1/auth/register` |

> ⚠️ 生产上线前务必更换所有密码和密钥。

---

## 二、生产部署

### 前置要求

- **Linux 服务器** (Ubuntu 22.04+ / Debian 12+)
- **Docker** 20.10+ + **Docker Compose v2+**
- **至少 2 个域名** (API + 商店)，A 记录指向服务器 IP
- **4C8G** 内存起步，推荐 8C16G

### 第一步: 克隆仓库

```bash
git clone https://github.com/Hypertension42/stargate.git
cd stargate/deploy
```

### 第二步: 运行初始化脚本

```bash
chmod +x scripts/init.sh
./scripts/init.sh
```

该脚本会：
1. 检查 Docker、git、openssl、curl 是否安装
2. 从 `.env.example` 生成 `.env`，**自动生成所有密钥**
3. 从模板生成 `dujiao-config.yml`
4. 创建必要目录
5. 预拉取 Docker 基础镜像

> 脚本输出的管理员初始密码请务必记下。

### 第三步: 编辑配置

```bash
# 1. 编辑 .env，填入实际域名和邮箱
nano .env
```

关键变量：
```bash
API_DOMAIN=api.your-domain.com      # 你的 API 域名
SHOP_DOMAIN=shop.your-domain.com    # 你的商店域名
ADMIN_EMAIL=admin@your-domain.com   # 管理员邮箱
```

```bash
# 2. 编辑 Nginx 站点配置，替换域名
nano nginx/sites-enabled/api.conf
nano nginx/sites-enabled/shop.conf
```

将配置文件中的 `api.your-domain.com` 和 `shop.your-domain.com` 替换为你的实际域名。

### 第四步: 启动全部服务

```bash
docker compose up -d
```

### 第五步: 查看状态

```bash
# 查看所有容器运行状态
docker compose ps

# 查看日志
docker compose logs -f

# 查看管理员初始密码（如 AUTO_SETUP 自动生成）
docker compose logs sub2api | grep -i password
```

### 服务列表

| 服务 | 容器名 | 端口 | 说明 |
|------|--------|------|------|
| nginx | stargate-nginx | 80, 443 | 反向代理入口 |
| sub2api | stargate-api | 8080 (内网) | AI 中转网关 |
| dujiao-api | stargate-shop-api | 8080 (内网) | 分佣发卡 API |
| postgres | stargate-postgres | 5432 (内网) | 网关数据库 |
| redis | stargate-redis | 6379 (内网) | 缓存 + 任务队列 |

### 数据持久化

| Volume | 内容 |
|--------|------|
| `sub2api_data` | 网关配置 + 上传文件 |
| `postgres_data` | 用户/订单/日志数据 |
| `redis_data` | Redis AOF 持久化 |
| `dujiao_data` | 商店 SQLite 数据库 |
| `dujiao_uploads` | 商品图片上传 |

---

## 三、前端构建与部署

管理后台和用户商店在生产环境需先构建为静态文件，再用 Nginx 分发。

### 构建管理后台

```bash
cd shop/admin
pnpm install
pnpm build        # 输出到 dist/
```

### 构建用户商店

```bash
cd shop/user
pnpm install
pnpm build        # 输出到 dist/
```

### Docker 构建 (独立部署时)

```bash
# 管理后台 (构建后由 Nginx 托管)
cd shop/admin
docker build -t stargate-admin-web .

# 用户商店
cd shop/user
docker build -t stargate-user-web .
```

---

## 四、SSL 配置 (正式上线)

使用 acme.sh 签发免费 Let's Encrypt 证书：

```bash
# 1. 安装 acme.sh
curl https://get.acme.sh | sh

# 2. 签发证书
acme.sh --issue -d api.your-domain.com --nginx
acme.sh --issue -d shop.your-domain.com --nginx

# 3. 安装证书到指定目录
mkdir -p deploy/ssl/api.your-domain.com deploy/ssl/shop.your-domain.com
acme.sh --install-cert -d api.your-domain.com \
  --key-file deploy/ssl/api.your-domain.com/privkey.pem \
  --fullchain-file deploy/ssl/api.your-domain.com/fullchain.pem
acme.sh --install-cert -d shop.your-domain.com \
  --key-file deploy/ssl/shop.your-domain.com/privkey.pem \
  --fullchain-file deploy/ssl/shop.your-domain.com/fullchain.pem

# 4. 取消 docker-compose.yml 中 ssl 卷挂载的注释
#    - ./ssl:/etc/nginx/ssl:ro

# 5. 取消 nginx/sites-enabled/*.conf 中 SSL 的注释

# 6. 重启 Nginx
docker compose restart nginx
```

---

## 五、与 GitHub 同步

### 首次克隆

```bash
git clone https://github.com/Hypertension42/stargate.git
cd stargate
```

### 日常同步

```bash
# 拉取最新代码
git pull origin main

# 本地有修改后，提交并推送
git add -A
git commit -m "描述你的改动"
git push origin main
```

### 查看同步状态

```bash
git status              # 查看本地改动
git log --oneline -5    # 查看最近提交
```

> 远程仓库地址: `https://github.com/Hypertension42/stargate.git`

---

## ⚠️ 关键配置提醒

1. **`underscores_in_headers on`** — Nginx 必须开启，否则 `session_id` 等带下划线的 Header 会被丢弃，粘性会话失效
2. **`JWT_SECRET`** — 生产环境必须固定值，否则容器重启后所有用户登录态丢失
3. **`TOTP_ENCRYPTION_KEY`** — 生产环境必须固定值，否则重启后 2FA 失效
4. **PostgreSQL `PGDATA`** — 已显式设置为挂载目录，确保数据不丢失
5. **`deploy/.env`** — 含密钥，已在 `.gitignore` 中排除，**切勿提交到 Git**
6. **Dujiao 配置优先级** — 发卡后端读 `config.yml` 而非 `.env`，改密码请改 `config.yml`

---

## 相关文档

- [部署详细指南](deploy/README.md)
- [凭据与端口清单](docs/凭据与端口清单.md)
- [任务分解](docs/AI中转站全栈交付任务分解.md)
- [卡密同步报告](docs/redeem-code-sync-report.md)
