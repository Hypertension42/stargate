# Stargate 生产迁移手册

## 目标规格

- 最低：4 vCPU / 8 GB RAM / 100 GB SSD。
- 推荐：8 vCPU / 16 GB RAM / 200 GB NVMe，独立备份盘或对象存储。
- Ubuntu 24.04 LTS、Docker Engine 与 Compose v2、Caddy 2。

## 迁移步骤

1. 在旧机运行 `deploy/scripts/backup-stargate.sh`，并校验 `SHA256SUMS`。
2. 在新机克隆仓库到 `/opt/stargate`，从安全密码库传入 `.env` 和 `dujiao-config.yml`；禁止提交密钥到 Git。
3. 复制备份目录到新机，启动 PostgreSQL/Redis 后运行 `restore-stargate.sh <备份目录>`。
4. 构建并同步 `shop/user/dist`、`shop/admin/dist` 到 Caddy 静态目录。
5. 用 hosts 临时解析验证登录、注册、支付回调、发卡、兑换与模型调用。
6. 将 `stargate`、`stargate-shop`、`stargate-admin` 三条 DNS A 记录切换到新 IP。
7. 运行 `smoke-test-public.sh`，观察 30 分钟日志和资源，再停止旧机写入。

## 回滚

DNS 改回旧 IP，重新启用旧机服务。确认流量回落后，保留新机数据快照以便排查。旧机至少保留 7 天，不要在迁移当天销毁。

## 上线闸门

- Sub2API 管理员完成合规声明确认。
- 配置合法取得的上游 API Base URL、密钥、模型清单和成本价，并完成一次低额度模型调用。
- 用支付渠道沙箱或最小金额完成支付、异步回调、发卡和退款全链路。
- SMTP 完成注册验证和密码重置邮件测试。
- 夜间备份 timer 处于 active，并完成一次恢复演练。
