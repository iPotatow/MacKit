#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
xcrun swiftc -parse-as-library script/SystemPreferencesCoreTests.swift \
  Sources/SystemTools/Features/SystemPreferences/{SystemPreferenceModels,SystemPreferenceMetadata,MacSystemPreferencesCatalog,SystemDefaultsClient,SystemPreferencesEngine}.swift \
  -o "$tmp/tests"
"$tmp/tests"
