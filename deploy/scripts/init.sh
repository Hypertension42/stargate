#!/usr/bin/env bash
# =============================================================================
# Stargate — 一键初始化脚本
# =============================================================================
# 用途: 在全新服务器上完成首次部署配置
# 用法: chmod +x init.sh && ./init.sh
# =============================================================================
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}  Stargate — AI 中转站部署初始化${NC}"
echo -e "${GREEN}============================================${NC}"
echo ""

# --- 1. 检查依赖 ---
echo -e "${YELLOW}[1/6] 检查依赖...${NC}"
for cmd in docker git openssl curl; do
    if ! command -v $cmd &>/dev/null; then
        echo -e "${RED}错误: $cmd 未安装，请先安装${NC}"
        exit 1
    fi
done
echo -e "  Docker:        $(docker --version | head -1)"
echo -e "  Docker Compose: $(docker compose version 2>/dev/null | head -1 || echo '请安装 Docker Compose v2+')"
echo -e "  OpenSSL:        $(openssl version)"

# --- 2. 创建 .env ---
echo ""
echo -e "${YELLOW}[2/6] 生成 .env 配置文件...${NC}"
if [ -f .env ]; then
    echo "  .env 已存在，跳过"
else
    cp .env.example .env

    # 自动生成安全密钥
    POSTGRES_PASSWORD=$(openssl rand -hex 32)
    JWT_SECRET=$(openssl rand -hex 32)
    TOTP_KEY=$(openssl rand -hex 32)
    DUJIAO_SK=$(openssl rand -hex 32)
    DUJIAO_JWT=$(openssl rand -hex 32)
    DUJIAO_UJWT=$(openssl rand -hex 32)
    ADMIN_PASSWORD=$(openssl rand -hex 8)

    # 替换占位符
    if [[ "$OSTYPE" == "darwin"* ]]; then
        # macOS sed
        sed -i '' "s/^POSTGRES_PASSWORD=.*/POSTGRES_PASSWORD=$POSTGRES_PASSWORD/" .env
        sed -i '' "s/^JWT_SECRET=.*/JWT_SECRET=$JWT_SECRET/" .env
        sed -i '' "s/^TOTP_ENCRYPTION_KEY=.*/TOTP_ENCRYPTION_KEY=$TOTP_KEY/" .env
        sed -i '' "s/^DUJIAO_SECRET_KEY=.*/DUJIAO_SECRET_KEY=$DUJIAO_SK/" .env
        sed -i '' "s/^DUJIAO_JWT_SECRET=.*/DUJIAO_JWT_SECRET=$DUJIAO_JWT/" .env
        sed -i '' "s/^DUJIAO_USER_JWT_SECRET=.*/DUJIAO_USER_JWT_SECRET=$DUJIAO_UJWT/" .env
        sed -i '' "s/^ADMIN_PASSWORD=.*/ADMIN_PASSWORD=$ADMIN_PASSWORD/" .env
        sed -i '' "s/^DUJIAO_ADMIN_PASSWORD=.*/DUJIAO_ADMIN_PASSWORD=$ADMIN_PASSWORD/" .env
    else
        # Linux sed
        sed -i "s/^POSTGRES_PASSWORD=.*/POSTGRES_PASSWORD=$POSTGRES_PASSWORD/" .env
        sed -i "s/^JWT_SECRET=.*/JWT_SECRET=$JWT_SECRET/" .env
        sed -i "s/^TOTP_ENCRYPTION_KEY=.*/TOTP_ENCRYPTION_KEY=$TOTP_KEY/" .env
        sed -i "s/^DUJIAO_SECRET_KEY=.*/DUJIAO_SECRET_KEY=$DUJIAO_SK/" .env
        sed -i "s/^DUJIAO_JWT_SECRET=.*/DUJIAO_JWT_SECRET=$DUJIAO_JWT/" .env
        sed -i "s/^DUJIAO_USER_JWT_SECRET=.*/DUJIAO_USER_JWT_SECRET=$DUJIAO_UJWT/" .env
        sed -i "s/^ADMIN_PASSWORD=.*/ADMIN_PASSWORD=$ADMIN_PASSWORD/" .env
        sed -i "s/^DUJIAO_ADMIN_PASSWORD=.*/DUJIAO_ADMIN_PASSWORD=$ADMIN_PASSWORD/" .env
    fi

    echo -e "  ${GREEN}已生成 .env 文件${NC}"
    echo -e "  ${YELLOW}管理员初始密码: ${ADMIN_PASSWORD}${NC}"
    echo ""
    echo -e "  ${YELLOW}请编辑 .env 设置域名和邮箱:${NC}"
    echo "    API_DOMAIN=api.your-domain.com"
    echo "    SHOP_DOMAIN=shop.your-domain.com"
    echo "    ADMIN_EMAIL=admin@your-domain.com"
fi

# --- 3. 生成 Dujiao 配置 ---
echo ""
echo -e "${YELLOW}[3/6] 生成 Dujiao-Next 配置文件...${NC}"
if [ -f dujiao-config.yml ]; then
    echo "  dujiao-config.yml 已存在，跳过"
else
    # Source the .env for variable values
    set -a; source .env; set +a
    cp dujiao-config.template.yml dujiao-config.yml
    if [[ "$OSTYPE" == "darwin"* ]]; then
        sed -i '' "s/DUJIAO_SECRET_KEY_PLACEHOLDER/${DUJIAO_SECRET_KEY:-default-key}/" dujiao-config.yml
        sed -i '' "s/DUJIAO_JWT_SECRET_PLACEHOLDER/${DUJIAO_JWT_SECRET:-default-key}/" dujiao-config.yml
        sed -i '' "s/DUJIAO_USER_JWT_SECRET_PLACEHOLDER/${DUJIAO_USER_JWT_SECRET:-default-key}/" dujiao-config.yml
        sed -i '' "s/DUJIAO_ADMIN_USERNAME_PLACEHOLDER/${DUJIAO_ADMIN_USERNAME:-admin}/" dujiao-config.yml
        sed -i '' "s/DUJIAO_ADMIN_PASSWORD_PLACEHOLDER/${DUJIAO_ADMIN_PASSWORD:-}/" dujiao-config.yml
        sed -i '' "s/REDIS_PASSWORD_PLACEHOLDER/${REDIS_PASSWORD:-}/g" dujiao-config.yml
    else
        sed -i "s/DUJIAO_SECRET_KEY_PLACEHOLDER/${DUJIAO_SECRET_KEY:-default-key}/" dujiao-config.yml
        sed -i "s/DUJIAO_JWT_SECRET_PLACEHOLDER/${DUJIAO_JWT_SECRET:-default-key}/" dujiao-config.yml
        sed -i "s/DUJIAO_USER_JWT_SECRET_PLACEHOLDER/${DUJIAO_USER_JWT_SECRET:-default-key}/" dujiao-config.yml
        sed -i "s/DUJIAO_ADMIN_USERNAME_PLACEHOLDER/${DUJIAO_ADMIN_USERNAME:-admin}/" dujiao-config.yml
        sed -i "s/DUJIAO_ADMIN_PASSWORD_PLACEHOLDER/${DUJIAO_ADMIN_PASSWORD:-}/" dujiao-config.yml
        sed -i "s/REDIS_PASSWORD_PLACEHOLDER/${REDIS_PASSWORD:-}/g" dujiao-config.yml
    fi
    echo -e "  ${GREEN}已生成 dujiao-config.yml${NC}"
fi

# --- 4. 准备前端目录 ---
echo ""
echo -e "${YELLOW}[4/6] 准备前端构建目录...${NC}"
mkdir -p ../shop/api
echo "  shop/api 目录已创建（将放 Dujiao-Next 后端源码用于 Docker build）"

# --- 5. 拉取镜像 ---
echo ""
echo -e "${YELLOW}[5/6] 拉取 Docker 镜像...${NC}"
docker pull weishaw/sub2api:latest
docker pull postgres:18-alpine
docker pull redis:8-alpine
docker pull nginx:alpine
echo -e "  ${GREEN}基础镜像拉取完成${NC}"
echo -e "  ${YELLOW}注意: Dujiao-Next 镜像将在首次 docker compose up 时本地构建${NC}"

# --- 6. 完成 ---
echo ""
echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}  初始化完成！${NC}"
echo -e "${GREEN}============================================${NC}"
echo ""
echo -e "下一步："
echo -e "  1. 编辑 ${YELLOW}.env${NC} 填入实际域名和邮箱"
echo -e "  2. 编辑 ${YELLOW}nginx/sites-enabled/*.conf${NC} 替换域名"
echo -e "  3. 将 Dujiao-Next 后端源码放入 ${YELLOW}../shop/api/${NC}"
echo -e "  4. 执行 ${YELLOW}docker compose up -d${NC}"
echo -e "  5. 访问中转站: ${YELLOW}http://api.your-domain.com${NC}"
echo -e "  6. 访问商店:   ${YELLOW}http://shop.your-domain.com${NC}"
echo ""
echo -e "管理员密码已自动生成，查看: ${YELLOW}docker compose logs sub2api | grep -i password${NC}"
