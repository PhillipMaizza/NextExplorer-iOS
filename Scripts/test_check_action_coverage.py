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


class FailureTests(unittest.TestCase):
    def test_only_cases_holding_a_result_can_fail(self):
        source = """
enum Action {
    case appeared
    case loaded(Result<[Int], Failure>)
    case saved(id: Int, Result<Bool, Failure>)
    case plain([Int])
}
"""
        self.assertEqual(check.fallible_cases(source), ["loaded", "saved"])

    def test_a_failure_is_named_by_key_path_or_by_value(self):
        for test in (
            r"await store.receive(\.loaded.failure) { $0.phase = .failed }",
            r"await store.receive(\.child.loaded.failure)",
            "await store.send(.loaded(.failure(.offline)))",
            "await store.send(.loaded(id: file.id,\n    .failure(.offline)))",
        ):
            with self.subTest(test):
                self.assertTrue(check.names_failure("loaded", test))

    def test_a_success_or_another_action_does_not_count(self):
        for test in (
            r"await store.receive(\.loaded.success)",
            r"await store.receive(\.loaded) { $0.phase = .failed }",
            r"await store.receive(\.loaded.success)" + "\n" + r"await store.receive(\.saved.failure)",
            r"await store.receive(\.reloaded.failure)",
        ):
            with self.subTest(test):
                self.assertFalse(check.names_failure("loaded", test))


if __name__ == "__main__":
    unittest.main()
