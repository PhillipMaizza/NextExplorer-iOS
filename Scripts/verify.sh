#!/bin/bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-$(Scripts/latest-xcode.sh)}"

IPHONE=DECFF30E-9F6B-44AF-BB97-6DE4D18C9876
IPAD=7BEFD299-1384-434B-8430-9CC12172DEBE

lint() {
  git ls-files -co --exclude-standard -z -- '*.swift' | while IFS= read -r -d '' file; do [ ! -f "$file" ] || printf '%s\0' "$file"; done |
    xargs -0 swiftlint lint --strict --quiet --force-exclude --baseline .swiftlint-baseline.json
}

self_tests() {
  local status=0
  for test in Scripts/test_*.py; do python3 "$test" || status=1; done
  return "$status"
}

uncommitted_rules() {
  local files=()
  while IFS= read -r file; do files+=("$file"); done < <(git diff --name-only --diff-filter=d HEAD && git ls-files -o --exclude-standard)
  [ "${#files[@]}" -eq 0 ] || python3 Scripts/check-house-rules.py --files "${files[@]}"
}

# Every rule the repository has, on the branch's commits and on what is not committed yet. The steps
# do not depend on each other, so they run at once and every failure shows in one run.
checks() {
  local logs failed=0 index
  local steps=(
    "swiftformat . --lint"
    "lint"
    "self_tests"
    "python3 Scripts/check-test-determinism.py"
    "python3 Scripts/check-house-rules.py --base origin/main"
    "uncommitted_rules"
    "python3 Scripts/check-comments.py"
    "python3 Scripts/check-action-coverage.py"
    "python3 Scripts/check-critical-translations.py"
    "python3 Scripts/sync-package-pins.py --check"
    "actionlint"
  )
  local pids=()
  logs=$(mktemp -d)
  for index in "${!steps[@]}"; do
    (${steps[$index]}) >"$logs/$index" 2>&1 &
    pids+=("$!")
  done
  for index in "${!steps[@]}"; do
    if wait "${pids[$index]}"; then
      echo "ok      ${steps[$index]}"
    else
      echo "FAILED  ${steps[$index]}"
      tail -60 "$logs/$index"
      failed=1
    fi
  done
  rm -rf "$logs"
  return "$failed"
}

# A warning in our own code fails the build; those of dependencies do not count.
build() {
  local log status=0
  log=$(mktemp)
  xcodebuild "$@" | tee "$log" || status=$?
  if grep -E "^$PWD/(Packages|NextExplorer)[^:]*:[0-9]+:[0-9]+: warning:" "$log" | sort -u | grep .; then
    echo "The build has warnings" >&2
    status=1
  fi
  rm -f "$log"
  return "$status"
}

# One workspace and one DerivedData per platform, as CI does: a module built through a project
# instead of the workspace recompiles, and so does one built into a second DerivedData.
MAC_DERIVED_DATA=/tmp/nextplorer-build-mac
IOS_DERIVED_DATA=/tmp/nextplorer-build

CACHE_PATH="$HOME/Library/Caches/nextplorer-compilation"
CACHE_LIMIT_KB=$((15 * 1024 * 1024))
CACHE=(COMPILATION_CACHE_ENABLE_CACHING=YES COMPILATION_CACHE_CAS_PATH="$CACHE_PATH")

# Xcode never shrinks a cache at a custom path. Left alone while a build, of any checkout, may be using it.
trim_cache() {
  [ -d "$CACHE_PATH" ] || return 0
  if pgrep -xq xcodebuild; then return 0; fi
  if [ "$(du -sk "$CACHE_PATH" | cut -f1)" -gt "$CACHE_LIMIT_KB" ]; then rm -rf "$CACHE_PATH"; fi
}

mac_tests() {
  local flags=(-workspace PackageTests.xcworkspace -scheme PackageTests -destination 'platform=macOS' -derivedDataPath "$MAC_DERIVED_DATA" -skipMacroValidation -skipPackagePluginValidation -enableCodeCoverage NO "${CACHE[@]}")
  build build-for-testing "${flags[@]}"
  xcodebuild test-without-building "${flags[@]}"
}

# Leaves the ids of the iOS only files it passed on, which the commit hook asks for.
ios_tests() {
  local flags=(-workspace PackageTests.xcworkspace -scheme PackageTests -destination "id=$IPHONE" -derivedDataPath "$IOS_DERIVED_DATA" -skipMacroValidation -skipPackagePluginValidation -enableCodeCoverage NO)
  local tested
  tested=$(python3 Scripts/written_rules.py)
  build build-for-testing "${flags[@]}"
  xcodebuild test-without-building "${flags[@]}"
  echo "$tested" >"$(git rev-parse --git-path ios-tests-passed)"
}

app() {
  local flags=(-workspace PackageTests.xcworkspace -scheme NextExplorer -skipMacroValidation -skipPackagePluginValidation CLANG_COVERAGE_MAPPING=NO "${CACHE[@]}")
  case "$1" in
    ios) build "${flags[@]}" -destination "id=$IPHONE" -derivedDataPath "$IOS_DERIVED_DATA" ENABLE_DEBUG_DYLIB=NO build ;;
    ipad) build "${flags[@]}" -destination "id=$IPAD" -derivedDataPath "$IOS_DERIVED_DATA" ENABLE_DEBUG_DYLIB=NO build ;;
    mac) build "${flags[@]}" -destination 'platform=macOS' -derivedDataPath "$MAC_DERIVED_DATA" CODE_SIGNING_ALLOWED=NO build ;;
    *) echo "usage: $0 app ios|ipad|mac" >&2; exit 2 ;;
  esac
}

# The Release build CI runs: code that only compiles in Debug breaks here and nowhere else.
release() {
  build build -project NextExplorer.xcodeproj -scheme NextExplorer -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath /tmp/nextplorer-build-release \
    -skipMacroValidation -skipPackagePluginValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO "${CACHE[@]}"
}

trim_cache

case "${1:-}" in
  checks) checks ;;
  mac-tests) mac_tests ;;
  ios-tests) ios_tests ;;
  app) app "${2:-}" ;;
  release) release ;;
  *) echo "usage: $0 checks|mac-tests|ios-tests|app ios|ipad|mac|release" >&2; exit 2 ;;
esac
