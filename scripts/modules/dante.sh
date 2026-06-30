#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "$ROOT_DIR/scripts/lib/common.sh"

log "Installing Dante"
apt_install dante-server

dante_user="${DANTE_USER:-socks}"
dante_password="$(ensure_runtime_value DANTE_PASSWORD "${DANTE_PASSWORD:-}")"
if [[ -z "$dante_password" ]]; then
  dante_password="$(random_password)"
fi

if ! id "$dante_user" >/dev/null 2>&1; then
  useradd --system --no-create-home --shell /usr/sbin/nologin "$dante_user"
fi
printf '%s:%s\n' "$dante_user" "$dante_password" | chpasswd

external_interface="${DANTE_EXTERNAL_INTERFACE:-}"
if [[ -z "$external_interface" ]]; then
  external_interface="$(detect_default_interface)"
fi
[[ -n "$external_interface" ]] || fail "could not detect external network interface; set DANTE_EXTERNAL_INTERFACE"

cp -a /etc/danted.conf "/etc/danted.conf.vpn-pack.bak.$(date +%Y%m%d%H%M%S)" 2>/dev/null || true

cat >/etc/danted.conf <<DANTED
# vpn-pack: password-protected SOCKS proxy only.
logoutput: syslog
internal: 0.0.0.0 port = ${DANTE_PORT:-1080}
external: $external_interface

socksmethod: username
user.privileged: root
user.unprivileged: nobody

client pass {
  from: 0.0.0.0/0 to: 0.0.0.0/0
  log: connect disconnect error
}

socks pass {
  from: 0.0.0.0/0 to: 0.0.0.0/0
  protocol: tcp udp
  log: connect disconnect error
}
DANTED

set_runtime_value DANTE_USER "$dante_user"
set_runtime_value DANTE_PASSWORD "$dante_password"
set_runtime_value DANTE_PORT "${DANTE_PORT:-1080}"
set_runtime_value DANTE_EXTERNAL_INTERFACE "$external_interface"

restart_enable danted.service
log "Dante installed"
