#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

echo "Mac-ESP32 runtime rollback helper"

if [[ "${1:-}" == "--remove-bonjour" && -x "$ROOT/tools/uninstall_bonjour_runtime.sh" ]]; then
  "$ROOT/tools/uninstall_bonjour_runtime.sh"
  shift
fi

if [[ -x "$ROOT/tools/rollback_v5.sh" ]]; then
  exec "$ROOT/tools/rollback_v5.sh" "$@"
fi

echo "No rollback_v5.sh found. See docs/TROUBLESHOOTING.md."
exit 1
