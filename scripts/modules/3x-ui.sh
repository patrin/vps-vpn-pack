#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "$ROOT_DIR/scripts/lib/common.sh"

log "Installing 3x-ui"

if [[ -n "${SERVER_HOST:-}" && -z "${SSL_HOST:-}" ]]; then
  export SSL_HOST="$SERVER_HOST"
fi

tmp_installer="$(mktemp)"
curl -fsSL https://raw.githubusercontent.com/mhsanaei/3x-ui/master/install.sh -o "$tmp_installer"
chmod 700 "$tmp_installer"

if [[ -n "${XUI_VERSION:-}" ]]; then
  XUI_NONINTERACTIVE=1 bash "$tmp_installer" "$XUI_VERSION"
else
  XUI_NONINTERACTIVE=1 bash "$tmp_installer"
fi

rm -f "$tmp_installer"

if [[ -f /etc/x-ui/install-result.env ]]; then
  set_runtime_value XUI_INSTALL_RESULT /etc/x-ui/install-result.env
  # shellcheck disable=SC1091
  source /etc/x-ui/install-result.env
  [[ -n "${XUI_USERNAME:-}" ]] && set_runtime_value XUI_USERNAME "$XUI_USERNAME"
  [[ -n "${XUI_PASSWORD:-}" ]] && set_runtime_value XUI_PASSWORD "$XUI_PASSWORD"
  [[ -n "${XUI_PANEL_PORT:-}" ]] && set_runtime_value XUI_PANEL_PORT "$XUI_PANEL_PORT"
  [[ -n "${XUI_WEB_BASE_PATH:-}" ]] && set_runtime_value XUI_WEB_BASE_PATH "$XUI_WEB_BASE_PATH"
  [[ -n "${XUI_ACCESS_URL:-}" ]] && set_runtime_value XUI_ACCESS_URL "$XUI_ACCESS_URL"
fi

log "3x-ui installed"
