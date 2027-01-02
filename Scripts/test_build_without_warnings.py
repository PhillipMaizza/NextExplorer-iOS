#!/usr/bin/env python3
"""Self check of build-without-warnings.sh: python3 Scripts/test_build_without_warnings.py"""
import os
import pathlib
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent


def run(output, status=0):
    with tempfile.TemporaryDirectory() as temp:
        fake = pathlib.Path(temp) / "xcodebuild"
        fake.write_text(f"#!/bin/sh\ncat <<'END'\n{output}\nEND\nexit {status}\n")
        fake.chmod(0o755)
        env = {**os.environ, "XCODEBUILD": str(fake)}
        return subprocess.run([ROOT / "Scripts/build-without-warnings.sh", "build"], env=env, capture_output=True, text=True)


class BuildWithoutWarningsTests(unittest.TestCase):
    def test_a_clean_build_passes(self):
        self.assertEqual(run("** BUILD SUCCEEDED **").returncode, 0)

    def test_a_warning_in_our_code_fails(self):
        for path in ("Packages/CoreModels/Tests/A.swift", "NextExplorer/App.swift", "NextExplorerUITests/B.swift"):
            with self.subTest(path):
                result = run(f"{ROOT}/{path}:3:5: warning: never mutated")
                self.assertEqual(result.returncode, 1)
                self.assertIn("never mutated", result.stderr)

    def test_a_warning_in_a_dependency_passes(self):
        self.assertEqual(run("/tmp/SourcePackages/checkouts/x/A.swift:3:5: warning: old").returncode, 0)

    def test_a_failed_build_keeps_its_exit_code(self):
        self.assertEqual(run("** BUILD FAILED **", status=65).returncode, 65)


if __name__ == "__main__":
    unittest.main()
