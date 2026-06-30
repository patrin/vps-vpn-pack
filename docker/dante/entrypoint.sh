#!/usr/bin/env bash
set -Eeuo pipefail

user="${DANTE_USER:-socks}"
password="${DANTE_PASSWORD:-}"
port="${DANTE_PORT:-1080}"
external_interface="${DANTE_EXTERNAL_INTERFACE:-}"

if [[ -z "$password" ]]; then
  printf 'DANTE_PASSWORD is required\n' >&2
  exit 1
fi

if ! id "$user" >/dev/null 2>&1; then
  useradd --no-create-home --shell /usr/sbin/nologin "$user"
fi
printf '%s:%s\n' "$user" "$password" | chpasswd

if [[ -z "$external_interface" ]]; then
  external_interface="$(ip route get 1.1.1.1 2>/dev/null | awk '{for (i=1; i<=NF; i++) if ($i == "dev") {print $(i+1); exit}}')"
fi

if [[ -z "$external_interface" ]]; then
  printf 'Could not detect external interface; set DANTE_EXTERNAL_INTERFACE\n' >&2
  exit 1
fi

cat >/etc/danted.conf <<DANTED
# vpn-pack: password-protected SOCKS proxy only.
logoutput: stderr
internal: 0.0.0.0 port = $port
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

exec danted -f /etc/danted.conf -N 4
