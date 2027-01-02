#!/bin/bash
# Runs xcodebuild with the given arguments and fails when our own code has a compiler warning, in the
# app, its extensions, the packages or the tests. Warnings of dependencies do not count.
set -uo pipefail
root=$(cd "$(dirname "$0")/.." && pwd -P)
log=$(mktemp)
trap 'rm -f "$log"' EXIT
"${XCODEBUILD:-xcodebuild}" "$@" | tee "$log"
status=${PIPESTATUS[0]}
if grep -E "^$root/(Packages|NextExplorer)[^:]*:[0-9]+:[0-9]+: warning:" "$log" | sort -u | grep . >&2; then
  echo "The build has warnings" >&2
  [ "$status" -ne 0 ] || status=1
fi
exit "$status"
