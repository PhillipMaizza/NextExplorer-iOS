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

# One workspace and one DerivedData per platform, as CI does: a module built through a project
# instead of the workspace recompiles, and so does one built into a second DerivedData.
MAC_DERIVED_DATA=/tmp/nextplorer-build-mac
IOS_DERIVED_DATA=/tmp/nextplorer-build

mac_tests() {
  local flags=(-workspace PackageTests.xcworkspace -scheme PackageTests -destination 'platform=macOS' -derivedDataPath "$MAC_DERIVED_DATA" -skipMacroValidation -skipPackagePluginValidation -enableCodeCoverage NO)
  xcodebuild build-for-testing "${flags[@]}"
  xcodebuild test-without-building "${flags[@]}"
}

app() {
  local flags=(-workspace PackageTests.xcworkspace -scheme NextExplorer -skipMacroValidation -skipPackagePluginValidation CLANG_COVERAGE_MAPPING=NO)
  case "$1" in
    ios) xcodebuild "${flags[@]}" -destination "id=$IPHONE" -derivedDataPath "$IOS_DERIVED_DATA" ENABLE_DEBUG_DYLIB=NO build ;;
    ipad) xcodebuild "${flags[@]}" -destination "id=$IPAD" -derivedDataPath "$IOS_DERIVED_DATA" ENABLE_DEBUG_DYLIB=NO build ;;
    mac) xcodebuild "${flags[@]}" -destination 'platform=macOS' -derivedDataPath "$MAC_DERIVED_DATA" build ;;
    *) echo "usage: $0 app ios|ipad|mac" >&2; exit 2 ;;
  esac
}

# The Release build CI runs: code that only compiles in Debug breaks here and nowhere else.
release() {
  xcodebuild build -project NextExplorer.xcodeproj -scheme NextExplorer -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath /tmp/nextplorer-build-release \
    -skipMacroValidation -skipPackagePluginValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO
}

case "${1:-}" in
  checks) checks ;;
  mac-tests) mac_tests ;;
  app) app "${2:-}" ;;
  release) release ;;
  *) echo "usage: $0 checks|mac-tests|app ios|ipad|mac|release" >&2; exit 2 ;;
esac
