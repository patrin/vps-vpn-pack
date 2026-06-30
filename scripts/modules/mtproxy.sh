#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "$ROOT_DIR/scripts/lib/common.sh"

MTPROXY_DIR="/opt/MTProxy"
MTPROXY_BIN="$MTPROXY_DIR/objs/bin/mtproto-proxy"
MTPROXY_USER="nobody"

log "Installing MTProxy"
apt_install build-essential libssl-dev zlib1g-dev make

if [[ ! -d "$MTPROXY_DIR/.git" ]]; then
  rm -rf "$MTPROXY_DIR"
  git clone https://github.com/TelegramMessenger/MTProxy "$MTPROXY_DIR"
else
  git -C "$MTPROXY_DIR" pull --ff-only
fi

make -C "$MTPROXY_DIR"

curl -fsSL https://core.telegram.org/getProxySecret -o "$MTPROXY_DIR/proxy-secret"
curl -fsSL https://core.telegram.org/getProxyConfig -o "$MTPROXY_DIR/proxy-multi.conf"

secret="$(ensure_runtime_value MTPROXY_SECRET "${MTPROXY_SECRET:-}")"
if [[ -z "$secret" ]]; then
  secret="$(random_hex 16)"
fi
set_runtime_value MTPROXY_SECRET "$secret"
set_runtime_value MTPROXY_PORT "${MTPROXY_PORT:-443}"
set_runtime_value MTPROXY_STATS_PORT "${MTPROXY_STATS_PORT:-8888}"

tag_args=()
if [[ -n "${MTPROXY_TAG:-}" ]]; then
  tag_args=(-P "$MTPROXY_TAG")
fi

cat >/etc/systemd/system/mtproxy.service <<SERVICE
[Unit]
Description=Telegram MTProxy
After=network.target

[Service]
Type=simple
WorkingDirectory=$MTPROXY_DIR
ExecStart=$MTPROXY_BIN -u $MTPROXY_USER -p ${MTPROXY_STATS_PORT:-8888} -H ${MTPROXY_PORT:-443} -S $secret ${tag_args[*]} --aes-pwd $MTPROXY_DIR/proxy-secret $MTPROXY_DIR/proxy-multi.conf -M ${MTPROXY_WORKERS:-1}
Restart=on-failure
RestartSec=5
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
SERVICE

restart_enable mtproxy.service

host="$(server_host)"
if [[ -n "$host" ]]; then
  set_runtime_value MTPROXY_LINK "tg://proxy?server=$host&port=${MTPROXY_PORT:-443}&secret=$secret"
fi

log "MTProxy installed"

