#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Packaging MacKit.app requires macOS."
  exit 2
fi

CONFIGURATION="${CONFIGURATION:-release}"
APP_VERSION="${APP_VERSION:-$(tr -d '[:space:]' < "$ROOT/VERSION")}"
ADHOC_SIGN="${ADHOC_SIGN:-1}"
BUNDLE_RUNTIME="${BUNDLE_RUNTIME:-1}"

# Keep the command array non-empty: macOS Bash 3.2 treats an empty array as
# unset when expanding it under `set -u`.
SWIFT_BUILD=(swift build -c "$CONFIGURATION")
if [[ -n "${SWIFT_SDK:-}" ]]; then
  SWIFT_BUILD+=(--sdk "$SWIFT_SDK")
fi
"${SWIFT_BUILD[@]}" --product MacKit
BIN_DIR="$("${SWIFT_BUILD[@]}" --show-bin-path)"
BIN="$BIN_DIR/MacKit"
APP="$ROOT/dist/MacKit.app"
RESOURCE_DIR="$ROOT/Sources/MacKitApp/Resources"

for resource in MacKitIcon.png XiaohongshuPlatformIcon.jpg DouyinPlatformIcon.jpg; do
  if [[ ! -f "$RESOURCE_DIR/$resource" ]]; then
    echo "Missing app resource: $RESOURCE_DIR/$resource" >&2
    exit 3
  fi
done

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/bridge"
cp "$BIN" "$APP/Contents/MacOS/MacKit"
chmod +x "$APP/Contents/MacOS/MacKit"
cp "$ROOT/LICENSE-CablePeek" "$APP/Contents/Resources/LICENSE-CablePeek"
cp "$RESOURCE_DIR/MacKitIcon.png" "$APP/Contents/Resources/MacKitIcon.png"
cp "$RESOURCE_DIR/XiaohongshuPlatformIcon.jpg" "$APP/Contents/Resources/XiaohongshuPlatformIcon.jpg"
cp "$RESOURCE_DIR/DouyinPlatformIcon.jpg" "$APP/Contents/Resources/DouyinPlatformIcon.jpg"
cp "$ROOT/Bridge/engine_bridge.py" "$APP/Contents/Resources/bridge/engine_bridge.py"
cp "$ROOT/Bridge/download_runtime.py" "$APP/Contents/Resources/bridge/download_runtime.py"
printf '%s\n' "$APP_VERSION" > "$APP/Contents/Resources/bundle-version.txt"

if [[ "$BUNDLE_RUNTIME" == "1" ]]; then
  "$ROOT/script/bundle_runtime.sh" "$APP"
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleExecutable</key><string>MacKit</string>
<key>CFBundleIdentifier</key><string>com.ipotatow.MacKit</string>
<key>CFBundleName</key><string>MacKit</string>
<key>CFBundleDisplayName</key><string>MacKit</string>
<key>CFBundleVersion</key><string>${APP_VERSION}</string>
<key>CFBundleShortVersionString</key><string>${APP_VERSION}</string>
<key>CFBundleIconFile</key><string>MacKitIcon.png</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST

/usr/bin/plutil -lint "$APP/Contents/Info.plist"

python3 "$ROOT/script/verify_bundle_links.py" "$APP"

if [[ "$ADHOC_SIGN" == "1" ]]; then
  # Apple Silicon requires embedded Mach-O code to carry a signature. Sign the
  # portable Python interpreter, native wheels and helper binaries before the
  # outer app bundle.
  while IFS= read -r -d '' candidate; do
    if [[ -x "$candidate" || "$candidate" == *.dylib || "$candidate" == *.so ]]; then
      if /usr/bin/file -b "$candidate" | /usr/bin/grep -q 'Mach-O'; then
        /usr/bin/codesign --force --sign - "$candidate"
      fi
    fi
  done < <(/usr/bin/find "$APP" -type f -print0)

  /usr/bin/codesign --force --deep --sign - "$APP"
  /usr/bin/codesign --verify --deep --strict "$APP"
fi

printf '%s\n' "$APP"
