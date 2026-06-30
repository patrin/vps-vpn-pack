#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "$ROOT_DIR/scripts/lib/common.sh"

log "Installing Squid"
apt_install squid apache2-utils

squid_user="${SQUID_USER:-proxy}"
squid_password="$(ensure_runtime_value SQUID_PASSWORD "${SQUID_PASSWORD:-}")"
if [[ -z "$squid_password" ]]; then
  squid_password="$(random_password)"
fi

install -d -m 750 -o proxy -g proxy /etc/squid
printf '%s\n' "$squid_password" | htpasswd -Bci /etc/squid/passwd "$squid_user"
chown proxy:proxy /etc/squid/passwd
chmod 640 /etc/squid/passwd

cp -a /etc/squid/squid.conf "/etc/squid/squid.conf.vpn-pack.bak.$(date +%Y%m%d%H%M%S)" 2>/dev/null || true

cat >/etc/squid/squid.conf <<SQUID
# vpn-pack: password-protected HTTP proxy only.
auth_param basic program /usr/lib/squid/basic_ncsa_auth /etc/squid/passwd
auth_param basic realm vpn-pack
acl authenticated proxy_auth REQUIRED

http_port ${SQUID_PORT:-3128}
http_access allow authenticated
http_access deny all

via off
forwarded_for delete
request_header_access X-Forwarded-For deny all
request_header_access Via deny all
request_header_access Cache-Control deny all
SQUID

set_runtime_value SQUID_USER "$squid_user"
set_runtime_value SQUID_PASSWORD "$squid_password"
set_runtime_value SQUID_PORT "${SQUID_PORT:-3128}"

restart_enable squid.service
log "Squid installed"
