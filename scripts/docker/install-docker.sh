#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ENV_FILE="$ROOT_DIR/.env"
ENV_EXAMPLE="$ROOT_DIR/.env.example"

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

random_hex() {
  openssl rand -hex "$1"
}

random_password() {
  openssl rand -base64 24 | tr '+/' '-_' | tr -d '=\n'
}

random_username() {
  printf 'xui_%s' "$(random_hex 4)"
}

ensure_env_file() {
  if [[ ! -f "$ENV_FILE" ]]; then
    cp "$ENV_EXAMPLE" "$ENV_FILE"
    chmod 600 "$ENV_FILE"
    log "Created .env from .env.example"
  fi
}

env_value() {
  local key="$1"
  awk -F= -v key="$key" '$1 == key {print substr($0, index($0, "=") + 1)}' "$ENV_FILE" | tail -n 1
}

set_env_value() {
  local key="$1"
  local value="$2"
  local tmp

  tmp="$(mktemp)"
  awk -F= -v key="$key" '$1 != key {print}' "$ENV_FILE" > "$tmp"
  printf '%s=%s\n' "$key" "$value" >> "$tmp"
  install -m 600 "$tmp" "$ENV_FILE"
  rm -f "$tmp"
}

ensure_secret() {
  local key="$1"
  local generator="$2"
  local value

  value="$(env_value "$key")"
  if [[ -z "$value" ]]; then
    case "$generator" in
      hex16) value="$(random_hex 16)" ;;
      password) value="$(random_password)" ;;
      path) value="/$(random_hex 8)" ;;
      username) value="$(random_username)" ;;
      *) fail "unknown secret generator: $generator" ;;
    esac
    set_env_value "$key" "$value"
    log "Generated $key"
  fi
}

normalize_xui_path() {
  local path

  path="$(env_value XUI_INIT_WEB_BASE_PATH)"
  [[ -n "$path" ]] || return
  case "$path" in
    /*) ;;
    *) path="/$path" ;;
  esac
  set_env_value XUI_INIT_WEB_BASE_PATH "$path"
}

install_docker_packages() {
  if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
    if command -v openssl >/dev/null 2>&1 && command -v curl >/dev/null 2>&1; then
      return
    fi
  fi

  log "Installing required OS packages"
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y curl docker.io docker-compose-plugin openssl
  systemctl enable docker
  systemctl start docker
}

compose() {
  docker compose --env-file "$ENV_FILE" -f "$ROOT_DIR/docker-compose.yml" "$@"
}

detect_server_host() {
  local host

  host="$(env_value SERVER_HOST)"
  if [[ -n "$host" ]]; then
    printf '%s' "$host"
    return
  fi

  if command -v curl >/dev/null 2>&1; then
    host="$(curl -fsS --max-time 5 https://api.ipify.org 2>/dev/null || true)"
  fi
  if [[ -z "$host" ]]; then
    host="$(hostname -I 2>/dev/null | awk '{print $1}')"
  fi

  if [[ -n "$host" ]]; then
    set_env_value SERVER_HOST "$host"
    printf '%s' "$host"
  fi
}

urlencode() {
  local input="$1"
  local length="${#input}"
  local i char encoded=""

  LC_ALL=C
  for ((i = 0; i < length; i++)); do
    char="${input:i:1}"
    case "$char" in
      [a-zA-Z0-9.~_-]) encoded+="$char" ;;
      *) printf -v encoded '%s%%%02X' "$encoded" "'$char" ;;
    esac
  done

  printf '%s' "$encoded"
}

wait_for_xui() {
  local i

  for i in $(seq 1 60); do
    if docker exec vpn-pack-3x-ui /app/x-ui setting -show true >/dev/null 2>&1; then
      return 0
    fi
    sleep 2
  done

  return 1
}

apply_xui_credentials() {
  local username password port web_base_path

  username="$(env_value XUI_USERNAME)"
  password="$(env_value XUI_PASSWORD)"
  port="$(env_value XUI_PORT)"
  web_base_path="$(env_value XUI_INIT_WEB_BASE_PATH)"

  log "Applying 3x-ui panel credentials"
  if ! wait_for_xui; then
    fail "3x-ui container did not become ready"
  fi

  docker exec vpn-pack-3x-ui /app/x-ui setting \
    -username "$username" \
    -password "$password" \
    -port "$port" \
    -webBasePath "$web_base_path" \
    -resetTwoFactor=true >/dev/null

  docker restart vpn-pack-3x-ui >/dev/null
  if ! wait_for_xui; then
    fail "3x-ui container did not become ready after restart"
  fi
}

result_file_path() {
  local result_file

  result_file="$(env_value RESULT_FILE)"
  if [[ -z "$result_file" ]]; then
    result_file="vpn-pack-result.txt"
  fi

  case "$result_file" in
    /*) printf '%s' "$result_file" ;;
    *) printf '%s/%s' "$ROOT_DIR" "$result_file" ;;
  esac
}

write_result_file() {
  local host result_file mtproxy_secret mtproxy_port xui_port xui_path xui_user xui_password
  local squid_user squid_password squid_port dante_user dante_password dante_port
  local squid_url dante_url

  host="$(detect_server_host)"
  [[ -n "$host" ]] || fail "could not detect server address; set SERVER_HOST in .env"

  result_file="$(result_file_path)"
  mtproxy_secret="$(env_value MTPROXY_SECRET)"
  mtproxy_port="$(env_value MTPROXY_PORT)"
  xui_port="$(env_value XUI_PORT)"
  xui_path="$(env_value XUI_INIT_WEB_BASE_PATH)"
  xui_user="$(env_value XUI_USERNAME)"
  xui_password="$(env_value XUI_PASSWORD)"
  squid_user="$(env_value SQUID_USER)"
  squid_password="$(env_value SQUID_PASSWORD)"
  squid_port="$(env_value SQUID_PORT)"
  dante_user="$(env_value DANTE_USER)"
  dante_password="$(env_value DANTE_PASSWORD)"
  dante_port="$(env_value DANTE_PORT)"

  squid_url="http://$(urlencode "$squid_user"):$(urlencode "$squid_password")@$host:$squid_port"
  dante_url="socks5://$(urlencode "$dante_user"):$(urlencode "$dante_password")@$host:$dante_port"

  cat > "$result_file" <<RESULT
vpn-pack result
Generated: $(date -Is)
Server: $host

MTProxy:
tg://proxy?server=$host&port=$mtproxy_port&secret=$mtproxy_secret
https://t.me/proxy?server=$host&port=$mtproxy_port&secret=$mtproxy_secret

3x-ui admin panel:
URL: http://$host:$xui_port$xui_path
Username: $xui_user
Password: $xui_password

HTTP proxy:
$squid_url

SOCKS5 proxy:
$dante_url
RESULT

  chmod 600 "$result_file"
  log "Wrote result file: $result_file"
}

main() {
  require_root
  ensure_env_file
  install_docker_packages

  ensure_secret MTPROXY_SECRET hex16
  ensure_secret SQUID_PASSWORD password
  ensure_secret DANTE_PASSWORD password
  ensure_secret XUI_INIT_WEB_BASE_PATH path
  ensure_secret XUI_USERNAME username
  ensure_secret XUI_PASSWORD password
  normalize_xui_path

  log "Building and starting Docker services"
  compose up -d --build

  apply_xui_credentials
  write_result_file

  log "Docker services are running"
  compose ps

  printf '\nCredentials are in %s\n' "$ENV_FILE"
  printf 'Result file: %s\n' "$(result_file_path)"
}

main "$@"
