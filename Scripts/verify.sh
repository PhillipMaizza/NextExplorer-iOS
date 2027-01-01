#!/bin/bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-$(Scripts/latest-xcode.sh)}"

IPHONE=DECFF30E-9F6B-44AF-BB97-6DE4D18C9876
IPAD=7BEFD299-1384-434B-8430-9CC12172DEBE

checks() {
  swiftformat . --lint
  swiftlint lint --quiet --baseline .swiftlint-baseline.json
  python3 Scripts/check-test-determinism.py
  for test in Scripts/test_*.py; do python3 "$test"; done
  python3 Scripts/check-house-rules.py --base origin/main
  python3 Scripts/check-action-coverage.py
}

# One workspace and one DerivedData per platform, as CI does: a module built through a project
# instead of the workspace recompiles, and so does one built into a second DerivedData.
MAC_DERIVED_DATA=/tmp/nextplorer-build-mac
IOS_DERIVED_DATA=/tmp/nextplorer-build

CACHE_PATH="$HOME/Library/Caches/nextplorer-compilation"
CACHE_LIMIT_KB=$((15 * 1024 * 1024))
CACHE=(COMPILATION_CACHE_ENABLE_CACHING=YES COMPILATION_CACHE_CAS_PATH="$CACHE_PATH")

# Xcode never shrinks a cache at a custom path.
trim_cache() {
  [ -d "$CACHE_PATH" ] || return 0
  if [ "$(du -sk "$CACHE_PATH" | cut -f1)" -gt "$CACHE_LIMIT_KB" ]; then rm -rf "$CACHE_PATH"; fi
}

mac_tests() {
  local flags=(-workspace PackageTests.xcworkspace -scheme PackageTests -destination 'platform=macOS' -derivedDataPath "$MAC_DERIVED_DATA" -skipMacroValidation -skipPackagePluginValidation -enableCodeCoverage NO "${CACHE[@]}")
  xcodebuild build-for-testing "${flags[@]}"
  xcodebuild test-without-building "${flags[@]}"
}

app() {
  local flags=(-workspace PackageTests.xcworkspace -scheme NextExplorer -skipMacroValidation -skipPackagePluginValidation CLANG_COVERAGE_MAPPING=NO "${CACHE[@]}")
  case "$1" in
    ios) xcodebuild "${flags[@]}" -destination "id=$IPHONE" -derivedDataPath "$IOS_DERIVED_DATA" ENABLE_DEBUG_DYLIB=NO build ;;
    ipad) xcodebuild "${flags[@]}" -destination "id=$IPAD" -derivedDataPath "$IOS_DERIVED_DATA" ENABLE_DEBUG_DYLIB=NO build ;;
    mac) xcodebuild "${flags[@]}" -destination 'platform=macOS' -derivedDataPath "$MAC_DERIVED_DATA" CODE_SIGNING_ALLOWED=NO build ;;
    *) echo "usage: $0 app ios|ipad|mac" >&2; exit 2 ;;
  esac
}

# The Release build CI runs: code that only compiles in Debug breaks here and nowhere else.
release() {
  xcodebuild build -project NextExplorer.xcodeproj -scheme NextExplorer -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath /tmp/nextplorer-build-release \
    -skipMacroValidation -skipPackagePluginValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO "${CACHE[@]}"
}

trim_cache

case "${1:-}" in
  checks) checks ;;
  mac-tests) mac_tests ;;
  app) app "${2:-}" ;;
  release) release ;;
  *) echo "usage: $0 checks|mac-tests|app ios|ipad|mac|release" >&2; exit 2 ;;
esac
