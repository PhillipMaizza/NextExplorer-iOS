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


class LawTests(unittest.TestCase):
    def test_a_rule_counts_for_its_own_feature_or_for_a_child_it_reaches(self):
        for test in (
            r"ChangeLaw<Foo>(\.saved, state: foo(), path: [.save])",
            "ReloadLaw<Foo>(\n            \\.saved,\n            state: foo())",
            r"StaleAnswerLaw<Foo<Section>>(\.saved, state: foo())",
            r"ChangeLaw<Parent>(\.foo.saved, state: parent())",
        ):
            with self.subTest(test):
                self.assertTrue(check.has_law("Foo", "saved", test, {"foo": {"Foo"}}))

    def test_another_feature_another_answer_or_a_plain_test_does_not_count(self):
        for test in (
            r"ChangeLaw<Bar>(\.saved, state: bar())",
            r"ChangeLaw<Foo>(\.loaded, state: foo())",
            r"ChangeLaw<Parent>(\.bar.saved, state: parent())",
            r"await store.receive(\.saved.failure)",
        ):
            with self.subTest(test):
                self.assertFalse(check.has_law("Foo", "saved", test, {"foo": {"Foo"}, "bar": {"Bar"}}))

    def test_an_answer_named_after_its_failure_needs_a_rule_too(self):
        source = """
enum Action {
    case loaded(Result<[Int], Failure>)
    case saveFailed(String)
    case stagingFailed
}
"""
        self.assertEqual(check.answering_cases(source), ["loaded", "saveFailed"])

    def test_a_child_action_leads_to_its_feature(self):
        source = "case foo(Foo.Action)\ncase sheet(PresentationAction<Bar.Action>)\ncase plain(Int)"
        self.assertEqual(check.children(source), {"foo": {"Foo"}, "sheet": {"Bar"}})

    def test_the_list_needs_reasons_and_loses_what_is_covered(self):
        self.assertEqual(check.law_findings({"Foo.saved"}, {"Foo.saved": "why"}), [])
        self.assertEqual(len(check.law_findings({"Foo.saved"}, {})), 1)
        self.assertEqual(len(check.law_findings(set(), {"Foo.saved": "why"})), 1)
        self.assertEqual(len(check.law_findings({"Foo.saved"}, {"Foo.saved": " "})), 1)


if __name__ == "__main__":
    unittest.main()
