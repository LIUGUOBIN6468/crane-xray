#!/bin/sh
set -e
: "${UUID:?UUID env var is required}"
PORT="${PORT:-8080}"
WS_PATH="${WS_PATH:-/tk-rail}"
cat > /usr/local/xray/config.json <<EOF
{
  "log": { "loglevel": "warning" },
  "inbounds": [
    {
      "listen": "127.0.0.1",
      "port": 18080,
      "protocol": "vless",
      "settings": {
        "clients": [ { "id": "${UUID}" } ],
        "decryption": "none"
      },
      "streamSettings": {
        "network": "ws",
        "wsSettings": { "path": "${WS_PATH}" }
      },
      "sniffing": { "enabled": true, "destOverride": ["http", "tls"] }
    }
  ],
  "outbounds": [ { "protocol": "freedom" } ]
}
EOF
cat > /etc/nginx/nginx.conf <<EOF
user root;
worker_processes 1;
pid /tmp/nginx.pid;
error_log /dev/stderr warn;
events { worker_connections 256; }
http {
  access_log off;
  server {
    listen 0.0.0.0:${PORT};
    location / {
      default_type text/plain;
      return 200 "ok\n";
    }
    location ${WS_PATH} {
      proxy_pass http://127.0.0.1:18080;
      proxy_http_version 1.1;
      proxy_set_header Upgrade \$http_upgrade;
      proxy_set_header Connection "upgrade";
      proxy_set_header Host \$host;
      proxy_read_timeout 86400s;
      proxy_send_timeout 86400s;
    }
  }
}
EOF
nginx -t -c /etc/nginx/nginx.conf
while true; do
  /usr/local/xray/xray run -config /usr/local/xray/config.json
  echo "xray exited, restarting in 2s" >&2
  sleep 2
done &
exec nginx -c /etc/nginx/nginx.conf -g 'daemon off;'
