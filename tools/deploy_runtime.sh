#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

echo "Mac-ESP32 runtime deploy helper"
echo "This wrapper keeps v7 docs clear while preserving existing scripts."

if [[ -x "$ROOT/tools/install_bonjour_runtime.sh" ]]; then
  "$ROOT/tools/install_bonjour_runtime.sh"
fi

if [[ -x "$ROOT/tools/deploy_v6_lite.sh" ]]; then
  exec "$ROOT/tools/deploy_v6_lite.sh" "$@"
fi

echo "No legacy deploy script found. See docs/INSTALL.md and docs/FIRST_RUN.md."
exit 1
