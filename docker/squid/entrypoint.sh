#!/usr/bin/env bash
set -Eeuo pipefail

user="${SQUID_USER:-proxy}"
password="${SQUID_PASSWORD:-}"
port="${SQUID_PORT:-3128}"

if [[ -z "$password" ]]; then
  printf 'SQUID_PASSWORD is required\n' >&2
  exit 1
fi

install -d -m 750 -o proxy -g proxy /etc/squid
printf '%s\n' "$password" | htpasswd -Bci /etc/squid/passwd "$user"
chown proxy:proxy /etc/squid/passwd
chmod 640 /etc/squid/passwd

cat >/etc/squid/squid.conf <<SQUID
# vpn-pack: password-protected HTTP proxy only.
auth_param basic program /usr/lib/squid/basic_ncsa_auth /etc/squid/passwd
auth_param basic realm vpn-pack
acl authenticated proxy_auth REQUIRED

http_port 0.0.0.0:$port
http_access allow authenticated
http_access deny all

via off
forwarded_for delete
request_header_access X-Forwarded-For deny all
request_header_access Via deny all
request_header_access Cache-Control deny all
SQUID

exec squid -N -f /etc/squid/squid.conf
