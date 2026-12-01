#!/usr/bin/env bash
set -Eeuo pipefail

NGINX_ENABLED="${NGINX_ENABLED:-true}"
PHP_ENABLED="${PHP_ENABLED:-true}"
WEB_PORT="${WEB_PORT:-${SERVER_PORT:-8080}}"
WEBROOT="${WEBROOT:-/home/container/www}"
NODE_START_CMD="${NODE_START_CMD:-}"
CLOUDFLARE_TUNNEL_ENABLED="${CLOUDFLARE_TUNNEL_ENABLED:-true}"
CLOUDFLARE_TUNNEL_TOKEN="${CLOUDFLARE_TUNNEL_TOKEN:-}"

if ! [[ "$WEB_PORT" =~ ^[0-9]+$ ]] || (( WEB_PORT < 1 || WEB_PORT > 65535 )); then
  echo "[xenntzy] ERROR: WEB_PORT harus antara 1 sampai 65535."
  exit 1
fi

mkdir -p "$WEBROOT" /tmp/nginx-client /tmp/nginx-proxy /tmp/nginx-fastcgi /tmp/nginx-uwsgi /tmp/nginx-scgi
touch /tmp/nginx-error.log /tmp/nginx-access.log /tmp/php-fpm.log /tmp/cloudflared.log

if [[ "$NGINX_ENABLED" == "true" || "$NGINX_ENABLED" == "1" ]]; then
  if [[ ! -f "$WEBROOT/index.html" && ! -f "$WEBROOT/index.php" ]]; then
    cat > "$WEBROOT/index.html" <<'HTML'
<!doctype html><html><head><meta charset="utf-8"><title>Website Ready</title></head>
<body><h1>Website is running</h1><p>Upload file HTML/PHP ke folder www, atau jalankan project Node.js lewat Startup / Console.</p></body></html>
HTML
  fi
fi

PIDS=()
NGINX_PID=""
PHP_PID=""
NODE_PID=""
TUNNEL_PID=""

# 1. Nginx + PHP-FPM (jalan di background, log diarahkan ke /tmp agar Console bersih)
if [[ "$NGINX_ENABLED" == "true" || "$NGINX_ENABLED" == "1" ]]; then
  PHP_LOCATION=""
  if [[ "$PHP_ENABLED" == "true" || "$PHP_ENABLED" == "1" ]]; then
    PHP_LOCATION='
    location ~ \.php$ {
      try_files $uri =404;
      include /etc/nginx/fastcgi_params;
      fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
      fastcgi_param HTTP_PROXY "";
      fastcgi_pass 127.0.0.1:9000;
    }'
  fi

  cat > /tmp/nginx.conf <<NGINX
worker_processes 1;
pid /tmp/nginx.pid;
error_log /tmp/nginx-error.log warn;
events { worker_connections 1024; }
http {
  include /etc/nginx/mime.types;
  default_type application/octet-stream;
  access_log /tmp/nginx-access.log;
  sendfile on;
  client_body_temp_path /tmp/nginx-client;
  proxy_temp_path /tmp/nginx-proxy;
  fastcgi_temp_path /tmp/nginx-fastcgi;
  uwsgi_temp_path /tmp/nginx-uwsgi;
  scgi_temp_path /tmp/nginx-scgi;
  server {
    listen ${WEB_PORT};
    server_name _;
    root "${WEBROOT}";
    index index.php index.html index.htm;
    client_max_body_size 64m;
    location / { try_files \$uri \$uri/ /index.php?\$query_string; }
    ${PHP_LOCATION}
    location ~ /\. { deny all; }
  }
}
NGINX

  if [[ "$PHP_ENABLED" == "true" || "$PHP_ENABLED" == "1" ]]; then
    cat > /tmp/php-fpm.conf <<'FPM'
[global]
daemonize = no
pid = /tmp/php-fpm.pid
error_log = /tmp/php-fpm.log
include = /tmp/php-fpm-pool.conf
FPM
    cat > /tmp/php-fpm-pool.conf <<'POOL'
[www]
listen = 127.0.0.1:9000
pm = ondemand
pm.max_children = 10
pm.process_idle_timeout = 10s
clear_env = no
catch_workers_output = yes
php_value[session.save_path] = /tmp
POOL
  fi

  nginx -c /tmp/nginx.conf -g 'daemon off;' >/tmp/nginx-error.log 2>&1 &
  NGINX_PID=$!
  PIDS+=("$NGINX_PID")

  if [[ "$PHP_ENABLED" == "true" || "$PHP_ENABLED" == "1" ]]; then
    php-fpm8.2 --nodaemonize --fpm-config /tmp/php-fpm.conf >/tmp/php-fpm.log 2>&1 &
    PHP_PID=$!
    PIDS+=("$PHP_PID")
  fi
fi

# 2. Node.js Auto-Start (opsional, jalan paralel di server yang sama)
if [[ -n "$NODE_START_CMD" ]]; then
  cd /home/container
  if [[ -f /home/container/package.json && ! -d /home/container/node_modules ]]; then
    echo "[xenntzy] Menjalankan npm install..."
    npm install --no-audit --no-fund || true
  fi
  echo "[xenntzy] Menjalankan aplikasi: ${NODE_START_CMD}"
  bash -c "$NODE_START_CMD" &
  NODE_PID=$!
  PIDS+=("$NODE_PID")
fi

# 3. Cloudflare Tunnel (otomatis jalan diam-diam di background saat Token diisi, log tidak muncul di Console)
if [[ -n "$CLOUDFLARE_TUNNEL_TOKEN" && "$CLOUDFLARE_TUNNEL_ENABLED" != "false" && "$CLOUDFLARE_TUNNEL_ENABLED" != "0" ]]; then
  cloudflared tunnel --no-autoupdate run --token "$CLOUDFLARE_TUNNEL_TOKEN" >/tmp/cloudflared.log 2>&1 &
  TUNNEL_PID=$!
  PIDS+=("$TUNNEL_PID")
fi

MONITOR_PID=""
cleanup() {
  kill ${MONITOR_PID:+"$MONITOR_PID"} ${NGINX_PID:+"$NGINX_PID"} ${PHP_PID:+"$PHP_PID"} ${NODE_PID:+"$NODE_PID"} ${TUNNEL_PID:+"$TUNNEL_PID"} 2>/dev/null || true
}
trap cleanup EXIT INT TERM

if (( ${#PIDS[@]} > 0 )); then
  (
    while true; do
      for pid in "${PIDS[@]}"; do
        if ! kill -0 "$pid" 2>/dev/null; then
          echo "[xenntzy] Service utama (PID $pid) berhenti."
          kill -TERM $$ 2>/dev/null || true
          exit 1
        fi
      done
      sleep 3
    done
  ) &
  MONITOR_PID=$!
fi

set +Eeuo pipefail
cd /home/container 2>/dev/null || true
echo "[xenntzy] Server ready | Port: ${WEB_PORT} | Nginx: ${NGINX_ENABLED} | PHP: ${PHP_ENABLED} | Node: $(node -v 2>/dev/null || echo '-')"
echo "[xenntzy] Console aktif di $(pwd). Ketik command langsung (contoh: ls, npm install, npm start, reload, logs)."

while IFS= read -r CMD; do
  [[ -z "$CMD" ]] && continue
  case "$CMD" in
    exit|logout)
      echo "[xenntzy] Gunakan tombol Stop di panel untuk mematikan server."
      ;;
    reload)
      if [[ -n "$NGINX_PID" ]]; then
        nginx -c /tmp/nginx.conf -s reload && echo "[xenntzy] Nginx reloaded."
      else
        echo "[xenntzy] Nginx tidak aktif."
      fi
      ;;
    logs)
      echo "=== Nginx Error Log ==="
      tail -n 20 /tmp/nginx-error.log 2>/dev/null || true
      echo "=== PHP-FPM Log ==="
      tail -n 20 /tmp/php-fpm.log 2>/dev/null || true
      ;;
    tunnel-log)
      tail -n 30 /tmp/cloudflared.log 2>/dev/null || true
      ;;
    *)
      echo "\$ $CMD"
      eval "$CMD" 2>&1 || true
      ;;
  esac
done

[[ -n "$MONITOR_PID" ]] && wait "$MONITOR_PID" 2>/dev/null || true
