#!/usr/bin/env python3
"""Self check for check-action-coverage.py: python3 Scripts/test_check_action_coverage.py"""
import importlib.util
import pathlib
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "check-action-coverage.py"
spec = importlib.util.spec_from_file_location("check_action_coverage", SCRIPT)
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)


class ActionCasesTests(unittest.TestCase):
    def test_top_level_cases_are_listed_with_payloads_and_nested_enums_skipped(self):
        source = """
struct FooFeature {
    enum Action: Equatable {
        case appeared
        case loaded(Int, label: String)
        case first, second
        case delegate(Delegate)

        enum Delegate: Equatable {
            case closed
        }
    }
    func other() { case notAnAction }
}
"""
        self.assertEqual(check.action_cases(source), ["appeared", "loaded", "first", "second", "delegate"])

    def test_a_file_without_an_action_enum_has_no_cases(self):
        self.assertEqual(check.action_cases("struct Plain { case x }"), [])


if __name__ == "__main__":
    unittest.main()
