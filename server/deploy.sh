#!/usr/bin/env bash
# 在服务器上执行：bash deploy.sh
# 复用已有 stickerbook-db-1 MySQL 容器，新建独立数据库 wordmonsters 和账号 wm_app。
# 不改动贴纸本项目的数据和代码；只往 stickerbook-api.conf 增加 /wm/ 反向代理。
set -euo pipefail

APP_DIR=/opt/wordmonsters
DB_CONTAINER=stickerbook-db-1
STICKER_DIR=/opt/stickerbook
NGINX_CONF=/etc/nginx/sites-available/stickerbook-api.conf

cd "$APP_DIR"
mkdir -p backup

if [ ! -f .env ]; then
  DB_PASS=$(openssl rand -base64 24 | tr -d '/+=' | cut -c1-24)
  JWT=$(openssl rand -base64 48 | tr -d '/+=' | cut -c1-48)
  cat > .env <<EOF
DB_NAME=wordmonsters
DB_USER=wm_app
DB_PASSWORD=$DB_PASS
JWT_SECRET=$JWT
ALLOW_SIGNUP=1
EOF
  chmod 600 .env
  echo "已生成 $APP_DIR/.env"
else
  echo "已有 .env，保持不变"
fi

set -a
# shellcheck disable=SC1091
source .env
set +a

ROOT_PW=$(grep '^MYSQL_ROOT_PASSWORD=' "$STICKER_DIR/.env" | cut -d= -f2)
if [ -z "$ROOT_PW" ]; then
  echo "找不到 stickerbook MySQL root 密码"
  exit 1
fi

echo "==> 创建 wordmonsters 数据库和 wm_app 账号（不影响 stickerbook）"
docker exec -i "$DB_CONTAINER" mysql -uroot -p"$ROOT_PW" <<SQL
CREATE DATABASE IF NOT EXISTS wordmonsters CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'%' IDENTIFIED BY '${DB_PASSWORD}';
ALTER USER '${DB_USER}'@'%' IDENTIFIED BY '${DB_PASSWORD}';
GRANT SELECT, INSERT, UPDATE, DELETE ON wordmonsters.* TO '${DB_USER}'@'%';
GRANT SELECT ON wordmonsters.* TO '${DB_USER}'@'%';
FLUSH PRIVILEGES;
SQL

if ! docker exec -i "$DB_CONTAINER" mysql -uroot -p"$ROOT_PW" wordmonsters -e "SELECT 1 FROM word LIMIT 1" >/dev/null 2>&1; then
  echo "==> 导入 schema.sql 初始数据"
  docker exec -i "$DB_CONTAINER" mysql -uroot -p"$ROOT_PW" wordmonsters < schema.sql
else
  echo "==> 表结构已存在，跳过导入"
fi

echo "==> 构建并启动 API 容器（127.0.0.1:18081）"
docker compose build
docker compose up -d

for i in $(seq 1 20); do
  if curl -fsS http://127.0.0.1:18081/healthz >/dev/null 2>&1; then
    echo "API 健康检查通过"
    break
  fi
  sleep 2
done
curl -fsS http://127.0.0.1:18081/healthz >/dev/null

echo "==> 给现有 api.awen.life nginx 增加 /wm/ 路径代理"
cp -a "$NGINX_CONF" "$NGINX_CONF.bak-wm-$(date +%Y%m%d%H%M%S)"
python3 - "$NGINX_CONF" <<'PY'
import sys

path = sys.argv[1]
s = open(path, encoding="utf-8").read()
marker = "wordmonsters_wm_proxy"
if marker in s:
    print("nginx /wm/ 已存在，跳过")
    sys.exit(0)

block = """    # ===== Word Monsters API（由 /opt/wordmonsters 部署，端口 18081） =====
    location ^~ /wm/ {
        proxy_pass http://127.0.0.1:18081/;
        proxy_http_version 1.1;
        proxy_set_header Host              $host;
        proxy_set_header X-Real-IP         $remote_addr;
        proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header Connection        "";
        proxy_read_timeout 30s;
        proxy_send_timeout 30s;
    }

"""

idx = s.rfind("    location / {")
if idx < 0:
    raise SystemExit("找不到 443 server 的 location /")
s = s[:idx] + block + s[idx:]
open(path, "w", encoding="utf-8").write(s)
print("已插入 /wm/ location")
PY

if nginx -t; then
  nginx -s reload
  echo "nginx 已 reload"
else
  echo "nginx -t 失败，请检查配置"
  exit 1
fi

echo "==> 每日备份 cron"
CRON_LINE="0 3 * * * cd $APP_DIR && docker exec stickerbook-db-1 sh -c 'exec mysqldump -uroot -p\"\$MYSQL_ROOT_PASSWORD\" --single-transaction wordmonsters' | gzip > backup/wordmonsters-\$(date +\%F).sql.gz && find backup -type f -mtime +7 -delete"
OLD_CRON=$(crontab -l 2>/dev/null | grep -v 'wordmonsters' || true)
( echo "$OLD_CRON"; echo "$CRON_LINE" ) | crontab -

echo "==> 验证 HTTPS"
curl -fsS https://api.awen.life/wm/healthz
echo
echo "完成"