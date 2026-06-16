# Stargate — AI 大模型中转站

全栈商业化 AI API 聚合网关平台。

## 项目结构

```
stargate/
├── gateway/          # 中转网关 (基于 Sub2API)
├── shop/             # 分佣发卡系统 (基于 Dujiao-Next)
├── web/              # 定制前端 (落地页 + 用户控制台)
├── docs/             # 文档与调研报告
├── tools/            # CLI 工具与脚本
└── deploy/           # 部署配置 (Docker Compose, Nginx)
```

## 技术栈

- **后端**: Go (Gin + Ent ORM) — 网关核心
- **前端**: Vue 3 + TypeScript — 用户控制台
- **数据库**: PostgreSQL 15+ + Redis 7+
- **支付**: 支付宝 / 微信支付 / Stripe
- **部署**: Docker Compose + Nginx

## 任务进度

参见 [AI中转站全栈交付任务分解.md](docs/AI中转站全栈交付任务分解.md)
