#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This script stages and launches the macOS .app and therefore requires macOS."
  echo "On non-macOS systems run: swift test && python3 -m unittest discover Bridge/tests"
  exit 2
fi

pkill -x MacKit 2>/dev/null || true

# Dev runs remain fast and reuse local Engines + system Python. Set
# BUNDLE_RUNTIME=1 to exercise the fully self-contained bundle locally.
CONFIGURATION=debug BUNDLE_RUNTIME="${BUNDLE_RUNTIME:-0}" \
  "$ROOT/script/package_app.sh" >/dev/null
APP="$ROOT/dist/MacKit.app"

export MACKIT_XHS_ROOT="${MACKIT_XHS_ROOT:-$ROOT/Engines/XHS-Downloader}"
export MACKIT_DOUK_ROOT="${MACKIT_DOUK_ROOT:-$ROOT/Engines/TikTokDownloader}"
/usr/bin/open -n "$APP"
echo "Launched $APP"
