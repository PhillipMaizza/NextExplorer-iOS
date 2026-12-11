#!/bin/bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

IPHONE=27C72F4C-1B08-41C5-A210-25B924004124
IPAD=26A95D81-0FA8-4A30-A562-12B58DBF0538

checks() {
  swiftformat . --lint
  swiftlint lint --quiet --baseline .swiftlint-baseline.json
  python3 Scripts/check-test-determinism.py
  for test in Scripts/test_*.py; do python3 "$test"; done
  python3 Scripts/check-house-rules.py --base origin/main
}

mac_tests() {
  local flags=(-workspace PackageTests.xcworkspace -scheme PackageTests -destination 'platform=macOS' -derivedDataPath /tmp/nextplorer-pkgtests-mac -skipMacroValidation -skipPackagePluginValidation)
  xcodebuild build-for-testing "${flags[@]}"
  xcodebuild test-without-building "${flags[@]}"
}

app() {
  case "$1" in
    ios) xcodebuild -project NextExplorer.xcodeproj -scheme NextExplorer -destination "id=$IPHONE" -derivedDataPath /tmp/nextplorer-build -skipMacroValidation -skipPackagePluginValidation ENABLE_DEBUG_DYLIB=NO build ;;
    ipad) xcodebuild -project NextExplorer.xcodeproj -scheme NextExplorer -destination "id=$IPAD" -derivedDataPath /tmp/nextplorer-build -skipMacroValidation -skipPackagePluginValidation ENABLE_DEBUG_DYLIB=NO build ;;
    mac) xcodebuild -project NextExplorer.xcodeproj -scheme NextExplorer -destination 'platform=macOS' -derivedDataPath /tmp/nextplorer-build-mac -skipMacroValidation -skipPackagePluginValidation build ;;
    *) echo "usage: $0 app ios|ipad|mac" >&2; exit 2 ;;
  esac
}

case "${1:-}" in
  checks) checks ;;
  mac-tests) mac_tests ;;
  app) app "${2:-}" ;;
  *) echo "usage: $0 checks|mac-tests|app ios|ipad|mac" >&2; exit 2 ;;
esac
