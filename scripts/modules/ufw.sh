#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "$ROOT_DIR/scripts/lib/common.sh"

log "Configuring UFW"
apt_install ufw

if is_enabled "${UFW_ALLOW_SSH:-1}"; then
  ufw allow OpenSSH
fi

is_enabled "${ENABLE_MTPROXY:-1}" && ufw allow "${MTPROXY_PORT:-443}/tcp"
is_enabled "${ENABLE_SQUID:-1}" && ufw allow "${SQUID_PORT:-3128}/tcp"
is_enabled "${ENABLE_DANTE:-1}" && ufw allow "${DANTE_PORT:-1080}/tcp"
is_enabled "${ENABLE_DANTE:-1}" && ufw allow "${DANTE_PORT:-1080}/udp"

ufw --force enable
ufw status verbose

