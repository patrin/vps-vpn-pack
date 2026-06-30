#!/usr/bin/env bash

RUNTIME_DIR="/etc/vpn-pack"
RUNTIME_ENV="$RUNTIME_DIR/runtime.env"

log() {
  printf '[vpn-pack] %s\n' "$*"
}

fail() {
  printf '[vpn-pack] ERROR: %s\n' "$*" >&2
  exit 1
}

require_root() {
  if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    fail "run as root, for example: sudo ./install.sh"
  fi
}

load_config() {
  local config_file="$1"

  if [[ -f "$config_file" ]]; then
    # shellcheck disable=SC1090
    set -a
    source "$config_file"
    set +a
    log "Loaded config: $config_file"
  else
    log "No vpn-pack.env found, using defaults"
  fi
}

init_runtime() {
  install -d -m 700 "$RUNTIME_DIR"
  touch "$RUNTIME_ENV"
  chmod 600 "$RUNTIME_ENV"
}

is_enabled() {
  case "${1:-}" in
    1|yes|true|on|enabled) return 0 ;;
    *) return 1 ;;
  esac
}

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || fail "missing command: $1"
}

apt_install() {
  DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
}

ensure_runtime_value() {
  local key="$1"
  local value="${2:-}"

  if [[ -z "$value" && -f "$RUNTIME_ENV" ]]; then
    value="$(awk -F= -v key="$key" '$1 == key {print substr($0, index($0, "=") + 1)}' "$RUNTIME_ENV" | tail -n 1)"
  fi

  printf '%s' "$value"
}

set_runtime_value() {
  local key="$1"
  local value="$2"
  local tmp

  tmp="$(mktemp)"
  if [[ -f "$RUNTIME_ENV" ]]; then
    awk -F= -v key="$key" '$1 != key {print}' "$RUNTIME_ENV" > "$tmp"
  fi
  printf '%s=%s\n' "$key" "$value" >> "$tmp"
  install -m 600 "$tmp" "$RUNTIME_ENV"
  rm -f "$tmp"
}

random_hex() {
  local bytes="${1:-16}"
  openssl rand -hex "$bytes"
}

random_password() {
  openssl rand -base64 24 | tr -d '\n'
}

detect_default_interface() {
  ip route get 1.1.1.1 2>/dev/null | awk '{for (i=1; i<=NF; i++) if ($i == "dev") {print $(i+1); exit}}'
}

server_host() {
  if [[ -n "${SERVER_HOST:-}" ]]; then
    printf '%s' "$SERVER_HOST"
    return
  fi

  hostname -I 2>/dev/null | awk '{print $1}'
}

restart_enable() {
  local service="$1"
  systemctl daemon-reload
  systemctl enable "$service"
  systemctl restart "$service"
}

print_summary() {
  local host
  host="$(server_host)"

  log "Bootstrap complete"
  printf '\nRuntime values: %s\n' "$RUNTIME_ENV"

  if [[ -f "$RUNTIME_ENV" ]]; then
    awk -F= '
      /^MTPROXY_/ || /^SQUID_/ || /^DANTE_/ || /^XUI_/ {
        if ($1 ~ /PASSWORD|SECRET/) {
          print $1"=<hidden>"
        } else {
          print $0
        }
      }
    ' "$RUNTIME_ENV"
  fi

  if [[ -n "$host" ]]; then
    printf '\nHost: %s\n' "$host"
  fi
}
