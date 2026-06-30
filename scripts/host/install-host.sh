#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/scripts/lib/common.sh"

main() {
  require_root
  load_config "$ROOT_DIR/vpn-pack.env"
  init_runtime

  log "Starting host-mode vpn-pack bootstrap"
  "$ROOT_DIR/scripts/modules/base.sh"

  if is_enabled "${ENABLE_MTPROXY:-1}"; then
    "$ROOT_DIR/scripts/modules/mtproxy.sh"
  else
    log "Skipping MTProxy"
  fi

  if is_enabled "${ENABLE_3X_UI:-1}"; then
    "$ROOT_DIR/scripts/modules/3x-ui.sh"
  else
    log "Skipping 3x-ui"
  fi

  if is_enabled "${ENABLE_SQUID:-1}"; then
    "$ROOT_DIR/scripts/modules/squid.sh"
  else
    log "Skipping Squid"
  fi

  if is_enabled "${ENABLE_DANTE:-1}"; then
    "$ROOT_DIR/scripts/modules/dante.sh"
  else
    log "Skipping Dante"
  fi

  if is_enabled "${ENABLE_UFW:-0}"; then
    "$ROOT_DIR/scripts/modules/ufw.sh"
  else
    log "Skipping UFW"
  fi

  print_summary
}

main "$@"
