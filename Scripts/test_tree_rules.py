#!/usr/bin/env python3
"""Self check of tree_rules.py: python3 Scripts/test_tree_rules.py"""
import pathlib
import unittest

import tree_rules
from tree_rules import RULES, Rule, findings

SOURCE = "Packages/FilesFeature/Sources/FilesFeature/Browse/Reducers/SampleFeature.swift"
REDUCER = "extension SampleFeature { var body: some ReducerOf<Self> {\n"


def names(source, path=SOURCE, whole=False, rules=RULES):
    return [finding.split(": ")[1] for finding in findings({path: source}, is_whole_tree=whole, rules=rules)]


class TreeRuleTests(unittest.TestCase):
    def test_every_rule_catches_its_own_example_and_passes_its_fix(self):
        for rule in RULES:
            with self.subTest(rule.name):
                self.assertIn(rule.name, names(REDUCER + rule.hit))
                self.assertNotIn(rule.name, names(REDUCER + rule.fine))

    def test_every_allowance_says_why(self):
        for rule in RULES:
            for file, (count, reason) in rule.allowed.items():
                with self.subTest(f"{rule.name} {file}"):
                    self.assertGreater(count, 0)
                    self.assertGreater(len(reason), 5)

    def test_previews_mocks_tests_and_comments_are_not_read(self):
        bad = REDUCER + "let now = Date()"
        self.assertEqual(names(REDUCER + "#Preview {\n let now = Date() }"), [])
        self.assertEqual(names(REDUCER + 'let text = "https://a.b" // Date()'), [])
        for path in (
            "Packages/AppFeature/Sources/AppFeature/Support/UITestSupport+Admin.swift",
            "Packages/FilesFeature/Sources/FilesFeature/Browse/Views/BrowsePreviews.swift",
            "Packages/FilesFeature/Tests/FilesFeatureTests/SampleTests.swift",
        ):
            with self.subTest(path):
                self.assertEqual(names(bad, path), [])

    def test_a_shipped_view_whose_name_ends_in_preview_is_read(self):
        path = "Packages/FilesSupport/Sources/FilesSupport/Views/Mac/SampleQuickLookPreview.swift"
        self.assertEqual(names(".sensoryFeedback(.success, trigger: a)", path), ["sensory feedback"])

    def test_code_after_a_link_in_a_string_is_read(self):
        self.assertEqual(names(REDUCER + 'open("https://a.b", at: Date())'), ["clock in a reducer"])

    def test_the_clock_rule_reads_reducers_only(self):
        self.assertEqual(names("let now = Date()"), [])

    def test_a_default_read_from_json_may_be_empty(self):
        line = "methods = (try? container.decodeIfPresent([Method].self, forKey: .methods)) ?? []"
        self.assertEqual(names(line), [])

    def test_an_allowance_covers_exactly_the_hits_it_names(self):
        rule = Rule("sample", "bad", "message", hit="bad", fine="good", allowed={"SampleFeature.swift": (1, "a reason")})
        self.assertEqual(findings({SOURCE: "bad"}, rules=(rule,)), [])
        self.assertEqual(len(findings({SOURCE: "bad\nbad"}, rules=(rule,))), 3)
        self.assertEqual(findings({SOURCE: "good"}, rules=(rule,)), ["SampleFeature.swift: 'sample' allows 1 here, only 0 left; lower it"])

    def test_reading_nothing_fails(self):
        self.assertIn("tree rules: no source file was read", findings({"README.md": ""}))

    def test_the_repository_has_files_to_read(self):
        self.assertTrue(any(tree_rules.is_shipped(str(path.relative_to(tree_rules.ROOT))) for path in pathlib.Path(tree_rules.ROOT / "Packages/CoreModels/Sources").rglob("*.swift")))


if __name__ == "__main__":
    unittest.main()
