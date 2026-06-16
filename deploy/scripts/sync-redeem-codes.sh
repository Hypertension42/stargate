#!/usr/bin/env bash
# =============================================================================
# 兑换码同步：Sub2API 生成 → Dujiao 导入卡密库存
# 用法: ./sync-redeem-codes.sh
# =============================================================================
set -euo pipefail

SUB2API="http://localhost:8080"
DUJIAO="http://localhost:8081"
SUB2API_EMAIL="${SUB2API_EMAIL:-admin@your-domain.com}"
SUB2API_PW="${SUB2API_PW:-12345678}"
DUJIAO_USER="${DUJIAO_USER:-admin}"
DUJIAO_PW="${DUJIAO_PW:-12345678}"
CODES_PER_PRODUCT="${CODES_PER_PRODUCT:-20}"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}  兑换码同步: Sub2API → Dujiao${NC}"
echo -e "${GREEN}============================================${NC}"
echo ""

# --- 登录 ---
echo -e "${YELLOW}登录中...${NC}"
SUB2API_TOKEN=$(curl -s -X POST "$SUB2API/api/v1/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$SUB2API_EMAIL\",\"password\":\"$SUB2API_PW\"}" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['data']['access_token'])")

DUJIAO_TOKEN=$(curl -s -X POST "$DUJIAO/api/v1/admin/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$DUJIAO_USER\",\"password\":\"$DUJIAO_PW\"}" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['data']['token'])")

# --- 调用 Python 核心逻辑 ---
python3 - "$SUB2API" "$SUB2API_TOKEN" "$DUJIAO" "$DUJIAO_TOKEN" "$CODES_PER_PRODUCT" << 'PYEOF'
import sys,json,requests,re,time

SUB2API=sys.argv[1]
SUB2API_TOKEN=sys.argv[2]
DUJIAO=sys.argv[3]
DUJIAO_TOKEN=sys.argv[4]
CODES_PER=int(sys.argv[5])

def log(msg): print(f"  {msg}")

# 获取 Dujiao 商品列表
log("获取 Dujiao 商品列表...")
resp=requests.get(f"{DUJIAO}/api/v1/admin/products?page_size=50",
    headers={"Authorization": f"Bearer {DUJIAO_TOKEN}"})
products=resp.json()['data']

results=[]
for p in products:
    pid=p['id']
    title=p['title'].get('zh-CN','?')
    skus=p.get('skus',[])
    sku_id=skus[0]['id'] if skus else 0

    # 解析兑换码面值和类型
    m=re.search(r'\$(\d+)', title)
    if m:
        value=float(m.group(1))
        code_type='balance'
    elif '入门版' in title:
        value=15.0; code_type='balance'
    elif '轻量版' in title:
        value=30.0; code_type='balance'
    elif '标准版' in title:
        value=50.0; code_type='balance'
    elif '高级版' in title:
        value=120.0; code_type='balance'
    else:
        log(f"跳过(无法识别面值): {title}")
        continue

    # 调用 Sub2API 生成兑换码
    log(f"生成: {title} (面值${value})")
    gen_resp=requests.post(f"{SUB2API}/api/v1/admin/redeem-codes/generate",
        json={"count":CODES_PER,"type":code_type,"value":value,"expires_in_days":365},
        headers={"Authorization": f"Bearer {SUB2API_TOKEN}","Content-Type":"application/json"})

    gen_data=gen_resp.json()
    codes_raw=gen_data.get('data',[])
    codes=[c['code'] for c in codes_raw if isinstance(c,dict) and 'code' in c]
    log(f"  → 生成了 {len(codes)} 个码")

    if not codes:
        log(f"  ⚠️ 未生成任何码，响应: {json.dumps(gen_data)[:200]}")
        continue

    # 导入 Dujiao
    batch_no=f"SUB2API-{int(value)}-{int(time.time())}"
    log(f"  导入 Dujiao (product={pid}, sku={sku_id})...")

    import_resp=requests.post(f"{DUJIAO}/api/v1/admin/card-secrets/batch",
        json={
            "product_id":pid,
            "sku_id":sku_id,
            "secrets":codes,
            "batch_no":batch_no,
            "note":title
        },
        headers={"Authorization": f"Bearer {DUJIAO_TOKEN}","Content-Type":"application/json"})

    import_data=import_resp.json()
    msg=import_data.get('msg',import_data.get('message','?'))
    created=import_data.get('data',{})
    if isinstance(created,dict):
        created_count=created.get('total_count',created.get('created',len(codes)))
    else:
        created_count=len(codes)
    log(f"  → {msg} ({created_count} 条)")

    results.append({"title":title,"count":len(codes),"status":msg})

# 验证
log("---")
log("最终库存状态:")
resp=requests.get(f"{DUJIAO}/api/v1/admin/products?page_size=50",
    headers={"Authorization": f"Bearer {DUJIAO_TOKEN}"})
for p in resp.json()['data']:
    title=p['title'].get('zh-CN','?')
    skus=p.get('skus',[])
    avail=skus[0].get('auto_stock_available',0) if skus else 0
    total=skus[0].get('auto_stock_total',0) if skus else 0
    log(f"  {title[:40]:40s} 可用库存: {avail}/{total}")

log("")
log("✅ 同步完成！每个商品现在有真实可用的兑换码库存。")
PYEOF

echo ""
echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}  同步完成${NC}"
echo -e "${GREEN}============================================${NC}"
echo ""
echo "下一步验证:"
echo "  1. 打开 http://localhost:5173 查看商品库存"
echo "  2. 在商店下单测试购买 → 拿到兑换码"
echo "  3. 去 http://localhost:8080/redeem 兑换 → 余额到账"
