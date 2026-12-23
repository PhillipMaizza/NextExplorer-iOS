#!/usr/bin/env python3
"""Self check for written_rules.py: python3 Scripts/test_written_rules.py"""

import re
import unittest

import written_rules as rules

TEST = "Packages/A/Tests/ATests/ATests.swift"
OTHER = "Packages/B/Tests/BTests/BTests.swift"
SOURCE = "Packages/AFeature/Sources/AFeature/Views/Screen.swift"
UTILS = rules.TEST_UTILS + "TestData+Files.swift"


def run(path, text, others=None):
    contents = {UTILS: 'public enum TestFile {\n    public static let aPDF = "a.pdf"\n}\n', **(others or {})}
    contents[path] = contents.get(path, "") + text if path == UTILS else text
    lines = list(enumerate(contents[path].splitlines(), start=1))
    if path == UTILS:
        lines = lines[3:]
    return rules.findings_for(
        {path: lines},
        contents,
        is_source=lambda p: "/Tests/" not in p,
        is_view_file=lambda p, c: "Feature/Sources" in p and ": View" in c,
        preview_line=lambda c: next((n for n, t in enumerate(c.splitlines(), 1) if t.startswith("#Preview")), None),
        is_token_definition=lambda p: False,
    )


def test_case(body, name="works"):
    return f"struct ATests {{\n    @Test\n    func {name}() {{\n{body}\n    }}\n}}\n"


class ValueTests(unittest.TestCase):
    def test_a_value_test_utils_holds(self):
        found = run(TEST, test_case('        open("a.pdf")'))
        self.assertEqual(len(found), 1)
        self.assertIn("TestFile.aPDF", found[0])

    def test_a_value_another_test_types_too(self):
        found = run(TEST, test_case('        open("b.pdf")'), {OTHER: test_case('        open("b.pdf")')})
        self.assertIn("name it once", found[0])

    def test_words_ids_and_interpolation_are_free(self):
        self.assertEqual(run(TEST, test_case('        open("A", "Photos", "\\(name).pdf")')), [])

    def test_adding_a_value_that_exists(self):
        found = run(UTILS, 'public extension TestFile {\n    static let firstPDF = "a.pdf"\n}\n')
        self.assertIn("already exists as TestFile.aPDF", found[0])

    def test_a_private_alias_of_a_shared_value(self):
        found = run(TEST, 'private enum Constants {\n    static let file = "a.pdf"\n}\n')
        self.assertIn("already exists", found[0])

    def test_a_word_with_another_meaning_is_free(self):
        word = {OTHER: "", UTILS: 'public enum TestSession {\n    public static let cookie = "secret"\n}\n'}
        self.assertEqual(run(TEST, 'private enum Constants {\n    static let passphrase = "secret"\n}\n', word), [])

    def test_a_text_l10n_common_has(self):
        source = "common.save\tSave\nfavorites.editSave\tsave\n"
        self.assertEqual(len(rules.check_new_strings([(2, "favorites.editSave\tsave")], source)), 1)
        self.assertEqual(rules.check_new_strings([(1, "common.save\tSave")], source), [])


class ShapeTests(unittest.TestCase):
    def test_a_loop_over_a_fixed_list(self):
        for source in ("[1, 2]", "Mode.allCases", "0 ..< 5"):
            with self.subTest(source):
                body = f"        for value in {source} {{\n            #expect(works(value))\n        }}"
                self.assertIn("loop around #expect", run(TEST, test_case(body))[0])

    def test_a_loop_over_results_or_setup_is_free(self):
        for body in (
            "        for file in stage() {\n            #expect(file.isReady)\n        }",
            "        for value in [1, 2] {\n            add(value)\n        }\n        #expect(sum == 3)",
        ):
            with self.subTest(body):
                self.assertEqual(run(TEST, test_case(body)), [])

    def test_twins_that_differ_in_values(self):
        def twin(name, value):
            return f"    @Test\n    func {name}() {{\n        let sum = add({value})\n        #expect(sum == {value})\n    }}\n"

        self.assertIn("one, two", run(TEST, "struct ATests {\n" + twin("one", 1) + twin("two", 2) + "}\n")[0])


class SourceTests(unittest.TestCase):
    def test_bare_numbers(self):
        for code in (".opacity(0.3)", ".lineLimit(3)", ".frame(width: 360)", ".seconds(4)", ".scale(scale: 0.94)"):
            with self.subTest(code):
                self.assertEqual(len(run(SOURCE, f"struct Screen: View {{\n    var body: some View {{ text{code} }}\n}}\n")), 1)

    def test_named_small_and_preview_values_are_free(self):
        for code in (
            "private enum Metrics {\n    static let hold = Duration.seconds(4)\n}\n",
            "struct Screen: View {\n    var body: some View { text.lineLimit(2).opacity(0) }\n}\n",
            "private struct ScreenPreview: View {\n    var body: some View {\n        text.frame(width: 360)\n    }\n}\n",
            "#Preview {\n    text.frame(width: 360)\n}\n",
        ):
            with self.subTest(code):
                self.assertEqual(run(SOURCE, code), [])

    def test_work_in_a_view(self):
        code = "struct Screen: View {\n    @State private var phase: DataPhase = .idle\n    func retry() { Task { await load() } }\n}\n"
        self.assertEqual(len(run(SOURCE, code)), 2)
        self.assertEqual(run(SOURCE, "struct Screen: View {\n    let a = await Task.detached { parse() }.value\n}\n"), [])


class IOSTests(unittest.TestCase):
    def test_only_package_code_behind_an_ios_condition(self):
        texts = {
            "Packages/A/a.swift": "#if os(iOS)\n#endif",
            "Packages/A/b.swift": "#if os(macOS)\n#endif",
            "NextExplorer/c.swift": "#if os(iOS)\n#endif",
        }
        found = rules.ios_only_blobs([(path, path[-7]) for path in texts], texts.get)
        self.assertEqual(found, {"a": "Packages/A/a.swift"})


class ExemptionTests(unittest.TestCase):
    def test_every_exemption_is_needed_and_has_a_reason(self):
        """The list only shrinks: an entry whose file no longer breaks its rule has to go."""
        for path, reasons in rules.exempt().items():
            with self.subTest(path):
                lines = list(enumerate((rules.ROOT / path).read_text().splitlines(), start=1))
                self.assertEqual(set(reasons), {"view work"}, "add the check for a new kind of exemption here")
                self.assertTrue(all(re.search(r"\w+ \w+", reason) for reason in reasons.values()))
                self.assertTrue(rules.check_view_work(lines))


if __name__ == "__main__":
    unittest.main()
