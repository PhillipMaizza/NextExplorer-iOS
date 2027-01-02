#!/usr/bin/env python3
"""Self check for ci-superseded-caches.py: python3 Scripts/test_ci_superseded_caches.py"""
import importlib.util
import pathlib
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "ci-superseded-caches.py"
spec = importlib.util.spec_from_file_location("ci_superseded_caches", SCRIPT)
caches = importlib.util.module_from_spec(spec)
spec.loader.exec_module(caches)

PINS = "7d" * 32
OLD_PINS = "3c" * 32
COMMIT = "ab" * 20


def cache(number, key, hour):
    return {"id": number, "key": key, "createdAt": f"2027-01-02T{hour:02}:00:00Z"}


class SupersededTests(unittest.TestCase):
    def test_only_the_newest_of_each_family_stays(self):
        listed = [
            cache(1, f"deriveddata-xcode27.3.0-{PINS}-{COMMIT}", 2),
            cache(2, f"deriveddata-xcode27.3.0-{PINS}-{COMMIT[::-1]}", 13),
            cache(3, f"deriveddata-mac-xcode27.3.0-{PINS}-{COMMIT}", 2),
            cache(4, f"release-cache-xcode27.3.0-{COMMIT}", 2),
            cache(5, f"spm-macOS-{PINS}", 1),
        ]
        self.assertEqual(caches.superseded(listed), [1])

    def test_a_new_xcode_or_new_pins_replace_the_old_entry(self):
        listed = [
            cache(1, f"deriveddata-mac-xcode27.3.0-{PINS}-{COMMIT}", 13),
            cache(2, f"deriveddata-mac-xcode27.2.0-{OLD_PINS}-{COMMIT}", 2),
            cache(3, f"spm-macOS-{PINS}", 13),
            cache(4, f"spm-macOS-{OLD_PINS}", 2),
        ]
        self.assertEqual(caches.superseded(listed), [2, 4])


if __name__ == "__main__":
    unittest.main()
