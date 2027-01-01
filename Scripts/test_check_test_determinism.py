#!/usr/bin/env python3
"""Self check for check-test-determinism.py: python3 Scripts/test_check_test_determinism.py"""
import importlib.util
import pathlib
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "check-test-determinism.py"
spec = importlib.util.spec_from_file_location("check_test_determinism", SCRIPT)
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)


class CountTests(unittest.TestCase):
    def test_a_clean_file_has_no_uses(self):
        self.assertEqual(check.count_in("let date = MockDate.date\nlet id = UUID(0)\n"), {})

    def test_wall_clock_dates_are_found(self):
        self.assertEqual(check.count_in("let a = Date()\nlet b = Date.now\n"), {"Date()": 1, "Date.now": 1})

    def test_a_literal_epoch_date_is_found_but_longer_names_are_not(self):
        self.assertEqual(check.count_in("Date(timeIntervalSince1970: 3)\nMockDate()\nStartDate()\n"), {"Date(timeIntervalSince1970:)": 1})

    def test_random_uuids_are_found_but_numbered_ones_are_not(self):
        self.assertEqual(check.count_in("UUID()\nUUID(0)\nUUID(uuidString: \"x\")\n"), {"UUID()": 1})

    def test_real_time_waits_are_found(self):
        counts = check.count_in("try await Task.sleep(for: .seconds(1))\nThread.sleep(forTimeInterval: 1)\nusleep(5)\n")
        self.assertEqual(counts, {"Task.sleep": 1, "Thread.sleep": 2})

    def test_real_preferences_are_found_but_the_in_memory_ones_are_not(self):
        counts = check.count_in("UserDefaults(suiteName: name)\nUserDefaults.standard\nUserDefaults()\nInMemoryDefaults()\n")
        self.assertEqual(counts, {"real UserDefaults": 3})

    def test_a_yield_spin_wait_is_found(self):
        self.assertEqual(check.count_in("while !done {\n    await Task.yield()\n}\n"), {"Task.yield": 1})

    def test_a_clock_sleep_is_found_too(self):
        self.assertEqual(check.count_in("try await clock.sleep(for: .seconds(1))\n"), {"clock.sleep": 1})

    def test_inline_json_is_found_but_fixture_reads_are_not(self):
        code = 'let a = Data(#"{"id":1}"#.utf8)\nlet b = Data("[1]".utf8)\nlet c = "{\\"id\\":1}"\n'
        self.assertEqual(check.count_in(code), {"inline JSON": 3})
        self.assertEqual(check.count_in("let d = try Fixture.data(FilesClientFixture.userAdmin, bundle: .module)\n"), {})

    def test_a_file_over_the_line_limit_counts_the_excess(self):
        self.assertEqual(check.count_in("\n" * 650), {"lines over 600": 50})
        self.assertEqual(check.count_in("\n" * 599), {})

    def test_real_clocks_are_found_but_test_clocks_are_not(self):
        self.assertEqual(check.count_in("let a = ContinuousClock()\nlet b = TestClock()\nlet c = ImmediateClock()\n"), {"ContinuousClock()": 1})

    def test_loose_exhaustivity_is_found(self):
        self.assertEqual(
            check.count_in("store.exhaustivity = .off\nstore.exhaustivity = .off(showSkippedAssertions: false)\nawait store.skipReceivedActions()\n"),
            {"exhaustivity off": 2, "skipReceivedActions": 1},
        )

    def test_system_randomness_is_found_but_a_seeded_generator_is_not(self):
        self.assertEqual(check.count_in("Int.random(in: 0..<3)\nitems.shuffled()\nFuzzStrings.random(using: &rng, maxLength: 4)\n"), {"random": 2})

    def test_an_extension_of_an_isolated_suite_is_covered_but_other_extensions_are_not(self):
        body = "extension Tests {\n    @Test func a() { _ = TestStore(initialState: 1) {} }\n}\n"
        isolated = check.isolated_suites(["@Suite(.isolatedDependencies)\n@MainActor\nstruct Tests {}\n"])
        self.assertEqual(check.count_in(body, isolated), {})
        self.assertIn(check.ISOLATION, check.count_in(body))

    def test_a_comment_is_not_code(self):
        self.assertEqual(check.count_in("// Date() is not used here\nlet x = 1 // UUID()\n"), {})

    def test_a_url_in_a_string_does_not_hide_the_rest_of_the_line(self):
        text = 'let url = "http://test-\\(UUID().uuidString)" // Date()\n'
        self.assertEqual(check.count_in(text), {"UUID()": 1})

    def test_relative_and_reference_dates_are_found(self):
        text = "Date(timeIntervalSinceNow: 60)\nDate(timeIntervalSinceReferenceDate: 8)\n"
        self.assertEqual(
            check.count_in(text),
            {"Date(timeIntervalSinceNow:)": 1, "Date(timeIntervalSinceReferenceDate:)": 1},
        )


class UITestTests(unittest.TestCase):
    def test_a_ui_test_sleep_is_found(self):
        text = "Thread.sleep(forTimeInterval: 1)\nusleep(200_000)\ntry await Task.sleep(for: .seconds(1))\n"
        self.assertEqual(
            check.count_patterns(text, check.UI_PATTERNS),
            {"Thread.sleep": 2, "Task.sleep": 1},
        )

    def test_a_ui_test_pause_on_an_unfulfilled_expectation_is_found(self):
        text = '_ = XCTWaiter.wait(for: [XCTestExpectation(description: "pause")], timeout: 2)\n'
        self.assertEqual(check.count_patterns(text, check.UI_PATTERNS), {"unfulfilled expectation": 1})

    def test_a_ui_test_may_wait_on_a_condition(self):
        text = "let ok = waitUntil(predicate, on: element)\nlet now = Date()\nXCTWaiter().wait(for: [e], timeout: 3)\n"
        self.assertEqual(check.count_patterns(text, check.UI_PATTERNS), {})

    def test_the_ui_tests_and_not_the_qa_harness_are_scanned(self):
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            (root / check.UI_TESTS / check.UI_EXCLUDED).mkdir(parents=True)
            (root / check.UI_TESTS / "Walk.swift").write_text("usleep(1)\n")
            (root / check.UI_TESTS / check.UI_EXCLUDED / "Harness.swift").write_text("usleep(1)\n")
            self.assertEqual(check.scan(root), {"NextExplorerUITests/Walk.swift": {"Thread.sleep": 1}})


class ViolationTests(unittest.TestCase):
    def test_no_uses_means_no_violations(self):
        self.assertEqual(check.violations({}), [])

    def test_every_use_is_a_violation(self):
        self.assertEqual(
            check.violations({"A.swift": {"Date()": 2, "Task.sleep": 1}, "B.swift": {"UUID()": 1}}),
            ["A.swift: Date() x2", "A.swift: Task.sleep x1", "B.swift: UUID() x1"],
        )


if __name__ == "__main__":
    unittest.main()
