#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mackit-state.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
SDK="${SWIFT_SDK:-$(xcrun --sdk macosx --show-sdk-path)}"
swiftc -sdk "$SDK" -module-cache-path "$TEST_DIR/module-cache" \
  -emit-library -emit-module -module-name MacKitCore \
  "$ROOT"/Sources/MacKitCore/*.swift -o "$TEST_DIR/libMacKitCore.dylib" \
  -emit-module-path "$TEST_DIR/MacKitCore.swiftmodule"
swiftc -sdk "$SDK" -module-cache-path "$TEST_DIR/module-cache" \
  -I "$TEST_DIR" -L "$TEST_DIR" -lMacKitCore -Xlinker -rpath -Xlinker "$TEST_DIR" \
  "$ROOT"/Sources/MacKitApp/Models/*.swift \
  "$ROOT/Sources/MacKitApp/Services/AsyncSemaphore.swift" \
  "$ROOT/Sources/MacKitApp/Services/BridgeClient.swift" \
  "$ROOT/Sources/MacKitApp/Services/ExifProcessingService.swift" \
  "$ROOT/Sources/MacKitApp/Services/PhotoLibraryService.swift" \
  "$ROOT/script/test_ui_state.swift" -o "$TEST_DIR/state-tests"
"$TEST_DIR/state-tests"
