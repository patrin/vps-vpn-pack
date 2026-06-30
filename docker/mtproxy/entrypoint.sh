#!/usr/bin/env bash
set -Eeuo pipefail

secret="${MTPROXY_SECRET:-}"
if [[ -z "$secret" ]]; then
  printf 'MTPROXY_SECRET is required\n' >&2
  exit 1
fi

mkdir -p /data

if [[ ! -s /data/proxy-secret ]]; then
  curl -fsSL https://core.telegram.org/getProxySecret -o /data/proxy-secret
fi

if [[ ! -s /data/proxy-multi.conf ]]; then
  curl -fsSL https://core.telegram.org/getProxyConfig -o /data/proxy-multi.conf
fi

tag_args=()
if [[ -n "${MTPROXY_TAG:-}" ]]; then
  tag_args=(-P "$MTPROXY_TAG")
fi

exec mtproto-proxy \
  -u nobody \
  -p "${MTPROXY_STATS_PORT:-8888}" \
  -H "${MTPROXY_PORT:-443}" \
  -S "$secret" \
  "${tag_args[@]}" \
  --aes-pwd /data/proxy-secret /data/proxy-multi.conf \
  -M "${MTPROXY_WORKERS:-1}"
