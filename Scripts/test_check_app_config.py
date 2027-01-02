#!/usr/bin/env python3
"""Self check of check-app-config.py: python3 Scripts/test_check_app_config.py"""
import importlib.util
import pathlib
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "check-app-config.py"
spec = importlib.util.spec_from_file_location("check_app_config", SCRIPT)
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)

SHARE = {"CFBundleLocalizations": ["en", "de"], "NSLocalNetworkUsageDescription": "Your server."}


def entitlements(group, keychain="$(AppIdentifierPrefix)app.shared"):
    return {check.GROUPS: [group], check.KEYCHAIN: [keychain]}


class AppConfigTests(unittest.TestCase):
    def test_a_complete_plist_passes(self):
        self.assertEqual(check.plist_findings("NextExplorerShare", SHARE, {"en", "de"}), [])

    def test_a_language_on_one_side_only_fails(self):
        self.assertIn("misses fr", check.plist_findings("NextExplorerShare", SHARE, {"en", "de", "fr"})[0])
        self.assertIn("lists de", check.plist_findings("NextExplorerShare", SHARE, {"en"})[0])

    def test_a_missing_or_blank_permission_text_fails(self):
        for text in ({}, {"NSLocalNetworkUsageDescription": " "}):
            with self.subTest(text):
                plist = {"CFBundleLocalizations": ["en"], **text}
                self.assertEqual(len(check.plist_findings("NextExplorerShare", plist, {"en"})), 1)

    def test_both_targets_share_a_group_with_the_platform_prefix(self):
        good = entitlements("group.app")
        self.assertEqual(check.entitlement_findings("", good, good), [])
        self.assertEqual(len(check.entitlement_findings("", good, entitlements("group.other"))), 1)
        self.assertEqual(len(check.entitlement_findings("-macOS", good, good)), 2)

    def test_only_fixed_exclusions_must_exist(self):
        swiftlint = 'excluded:\n  - "**/.build"\n  - Packages/A.swift\n\ndisabled_rules:\n  - todo\n'
        self.assertEqual(check.exclusions("--exclude **/.build,Packages/B.swift\n", swiftlint), ["Packages/A.swift", "Packages/B.swift"])


if __name__ == "__main__":
    unittest.main()
