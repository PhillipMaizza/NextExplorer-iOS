#!/usr/bin/env python3
"""The PackageTests scheme builds and runs each package's tests once: python3 Scripts/test_package_scheme.py"""
import pathlib
import unittest
import xml.etree.ElementTree as ElementTree

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCHEME = ROOT / "PackageTests.xcworkspace/xcshareddata/xcschemes/PackageTests.xcscheme"
NEEDS_AN_ENTITLED_APP = {"KeychainTests"}


def targets(tag):
    return sorted(entry.find("BuildableReference").get("BlueprintName") for entry in ElementTree.parse(SCHEME).iter(tag))


class PackageSchemeTests(unittest.TestCase):
    def test_every_test_target_runs_exactly_once(self):
        folders = {path.name for path in ROOT.glob("Packages/*/Tests/*") if any(path.rglob("*.swift"))}
        self.assertEqual(targets("TestableReference"), sorted(folders - NEEDS_AN_ENTITLED_APP))

    def test_no_target_is_listed_to_build_twice(self):
        built = targets("BuildActionEntry")
        self.assertEqual(built, sorted(set(built)))


if __name__ == "__main__":
    unittest.main()
