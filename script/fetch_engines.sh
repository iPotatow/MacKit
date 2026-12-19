#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/Engines"

XHS_REVISION="${XHS_REVISION:-1bfab502478f8fb771770602ab3c66521e4c0378}"
DOUK_REVISION="${DOUK_REVISION:-207e2184e1004f4f5bf87fb69231f3bb5731adbb}"

fetch_revision() {
  local url="$1"
  local revision="$2"
  local destination="$3"

  if [[ -d "$destination/.git" ]]; then
    git -C "$destination" fetch -q --depth 1 origin "$revision"
    git -C "$destination" checkout -q --detach FETCH_HEAD
    return
  fi

  rm -rf "$destination"
  git init -q "$destination"
  git -C "$destination" remote add origin "$url"
  git -C "$destination" fetch -q --depth 1 origin "$revision"
  git -C "$destination" checkout -q --detach FETCH_HEAD
}

fetch_revision "https://github.com/JoeanAmier/XHS-Downloader.git" "$XHS_REVISION" "$ROOT/Engines/XHS-Downloader"
fetch_revision "https://github.com/JoeanAmier/TikTokDownloader.git" "$DOUK_REVISION" "$ROOT/Engines/TikTokDownloader"

echo "Pinned engines ready under $ROOT/Engines"
