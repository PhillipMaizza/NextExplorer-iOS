#!/bin/bash
set -euo pipefail
for app in /Applications/Xcode[-_.]*.app; do
  license=$(plutil -extract licenseType raw "$app/Contents/Resources/LicenseInfo.plist" 2>/dev/null || true)
  case "$license" in *[Bb]eta*) continue ;; esac
  echo "$(plutil -extract CFBundleShortVersionString raw "$app/Contents/version.plist") $app/Contents/Developer"
done | sort -V | tail -1 | cut -d' ' -f2-
