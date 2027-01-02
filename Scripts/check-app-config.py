#!/usr/bin/env python3
"""Fail when the app or its share extension ships without something only its configuration can give it.
Each of these was missing once, and nothing but the store or a user's phone said so:

  languages         CFBundleLocalizations lists every table in Packages/Localization/translations, and English;
                    without it the system offers English only
  permission texts  a usage description for everything the target asks for; without one iOS stops the app
  privacy manifest  PrivacyInfo.xcprivacy beside the Info.plist; without one the store refuses the build
  shared storage    the same App Group and shared keychain group in both targets, or shared files never arrive;
                    on the Mac the group carries the team prefix, or the sandbox refuses it
  lint exclusions   a path .swiftformat or .swiftlint.yml excludes that is not there excludes nothing

  python3 Scripts/check-app-config.py
"""
import pathlib
import plistlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
USAGE = {
    "NextExplorer": ("NSCameraUsageDescription", "NSLocalNetworkUsageDescription", "NSMicrophoneUsageDescription", "NSPhotoLibraryAddUsageDescription"),
    "NextExplorerShare": ("NSLocalNetworkUsageDescription",),
}
GROUPS = "com.apple.security.application-groups"
KEYCHAIN = "keychain-access-groups"
GROUP_PREFIX = {"": "group.", "-macOS": "$(TeamIdentifierPrefix)"}


def languages_of(root):
    return {"en"} | {path.stem for path in (root / "Packages/Localization/translations").glob("*.tsv")}


def plist_findings(target, plist, languages):
    listed = set(plist.get("CFBundleLocalizations", []))
    found = [f"{target}/Info.plist: CFBundleLocalizations misses {code}" for code in sorted(languages - listed)]
    found += [f"{target}/Info.plist: CFBundleLocalizations lists {code}, which has no translations" for code in sorted(listed - languages)]
    return found + [f"{target}/Info.plist: no text for {key}" for key in USAGE[target] if not str(plist.get(key, "")).strip()]


def entitlement_findings(platform, app, share):
    found = []
    for key in (GROUPS, KEYCHAIN):
        if not set(app.get(key, [])) & set(share.get(key, [])):
            found.append(f"entitlements{platform}: the app and the share extension have no {key} in common")
    for group in app.get(GROUPS, []) + share.get(GROUPS, []):
        if not group.startswith(GROUP_PREFIX[platform]):
            found.append(f"entitlements{platform}: {group} must start with {GROUP_PREFIX[platform]}")
    return found


def exclusions(swiftformat, swiftlint):
    """The fixed paths both tools leave out; patterns with a wildcard match what comes and goes."""
    paths = [path for line in re.findall(r"^--exclude (.+)$", swiftformat, re.M) for path in line.split(",")]
    block = re.search(r"^excluded:\n((?:  - .+\n)+)", swiftlint, re.M)
    paths += re.findall(r'- "?([^"\n]+)"?', block.group(1)) if block else []
    return sorted({path.strip() for path in paths if "*" not in path})


def main():
    load = lambda path: plistlib.loads((ROOT / path).read_bytes())
    languages, found = languages_of(ROOT), []
    for target in USAGE:
        found += plist_findings(target, load(f"{target}/Info.plist"), languages)
        if not (ROOT / target / "PrivacyInfo.xcprivacy").exists():
            found.append(f"{target}: no PrivacyInfo.xcprivacy")
    for platform in GROUP_PREFIX:
        found += entitlement_findings(platform, *(load(f"{target}/{target}{platform}.entitlements") for target in USAGE))
    for path in exclusions((ROOT / ".swiftformat").read_text(), (ROOT / ".swiftlint.yml").read_text()):
        if not (ROOT / path).exists():
            found.append(f"lint exclusion {path} is not there")
    print("\n".join(found) if found else "App configuration: clean")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
