#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mode="${1:-docker}"

case "$mode" in
  docker|--docker)
    exec "$ROOT_DIR/scripts/docker/install-docker.sh"
    ;;
  host|--host)
    exec "$ROOT_DIR/scripts/host/install-host.sh"
    ;;
  *)
    printf 'Usage: sudo ./install.sh [docker|host]\n' >&2
    exit 2
    ;;
esac
