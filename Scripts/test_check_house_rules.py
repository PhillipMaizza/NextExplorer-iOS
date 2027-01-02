#!/usr/bin/env python3
"""Self check for check-house-rules.py: python3 Scripts/test_check_house_rules.py"""
import importlib.util
import pathlib
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "check-house-rules.py"
spec = importlib.util.spec_from_file_location("check_house_rules", SCRIPT)
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)

SOURCE = "Packages/FilesFeature/Sources/FilesFeature/Trash/Views/TrashView.swift"
TEST = "Packages/FilesFeature/Tests/FilesFeatureTests/TrashTests.swift"
DIFF = """diff --git a/{path} b/{path}
--- a/{path}
+++ b/{path}
@@ -3,0 +4,2 @@ struct A {{
+let a = 1
+let b = 2
@@ -9 +11 @@
-old
+let c = 3
"""


def lines_of(path, *texts, content=None, denylist=()):
    return check.check_lines(path, list(enumerate(texts, start=1)), content, list(denylist))


VIEW_FILE = "Packages/AuthFeature/Sources/AuthFeature/Views/LoginRow.swift"
VIEW_CONTENT = "struct LoginRow: View {\n}\n"


class ChildCallTests(unittest.TestCase):
    PATH = "Packages/FilesFeature/Sources/FilesFeature/Browse/Reducers/BrowseSomethingNewFeature.swift"

    def test_a_parent_calling_a_child_reducer_method_is_found(self):
        found = lines_of(self.PATH, "return BrowseDeleteFeature().ask(&state.deleteContext)")
        self.assertTrue(any("child reducer" in line for line in found))

    def test_composing_a_child_and_sending_it_an_action_pass(self):
        found = lines_of(self.PATH, "Scope(state: \\.deleteContext, action: \\.delete) { BrowseDeleteFeature() }", "return .send(.delete(.askButtonTapped))")
        self.assertFalse(any("child reducer" in line for line in found))


class AgnosticViewTests(unittest.TestCase):
    def test_a_view_reading_a_dependency_is_found(self):
        found = lines_of(VIEW_FILE, "@Dependency(\\.date) var date", content=VIEW_CONTENT)
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_support_package_is_found(self):
        path = "Packages/FilesSupport/Sources/FilesSupport/Views/FileRowView.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct FileRowView: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_settings_package_is_found(self):
        path = "Packages/FilesSettings/Sources/FilesSettings/Settings/Views/SettingsRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct SettingsRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_archive_reader_package_is_found(self):
        path = "Packages/FilesArchiveReader/Sources/FilesArchiveReader/Views/EntryRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct EntryRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_text_viewer_package_is_found(self):
        path = "Packages/FilesTextViewer/Sources/FilesTextViewer/Views/EntryRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct EntryRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_media_player_package_is_found(self):
        path = "Packages/FilesMediaPlayer/Sources/FilesMediaPlayer/Views/EntryRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct EntryRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_share_links_package_is_found(self):
        path = "Packages/FilesShareLinks/Sources/FilesShareLinks/Views/EntryRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct EntryRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_spotlight_package_is_found(self):
        path = "Packages/FilesSpotlight/Sources/FilesSpotlight/Views/SpotlightRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct SpotlightRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_transfers_package_is_found(self):
        path = "Packages/FilesTransfers/Sources/FilesTransfers/Uploads/Views/UploadRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct UploadRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_preview_package_is_found(self):
        path = "Packages/FilesPreview/Sources/FilesPreview/Views/Info/FileInfoRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct FileInfoRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_trash_package_is_found(self):
        path = "Packages/FilesTrash/Sources/FilesTrash/Views/TrashRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct TrashRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_archive_package_is_found(self):
        path = "Packages/FilesArchive/Sources/FilesArchive/Views/EntryRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct EntryRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_shared_package_is_found(self):
        path = "Packages/FilesShared/Sources/FilesShared/Views/LinkRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct LinkRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_view_in_the_files_server_settings_package_is_found(self):
        path = "Packages/FilesServerSettings/Sources/FilesServerSettings/Views/Server/RuleRow.swift"
        found = lines_of(path, "@Dependency(\\.date) var date", content="struct RuleRow: View {\n}\n")
        self.assertTrue(any("reads a dependency" in line for line in found))

    def test_a_reducer_reading_a_dependency_passes(self):
        found = lines_of(VIEW_FILE.replace("Views/LoginRow", "Reducers/LoginFeature"), "@Dependency(\\.date) var date", content="struct A {}\n")
        self.assertEqual(found, [])

    def test_a_leaf_view_taking_a_store_is_found_but_a_screen_passes(self):
        leaf = lines_of(VIEW_FILE, "let store: StoreOf<LoginFeature>", content=VIEW_CONTENT)
        screen = lines_of(VIEW_FILE.replace("LoginRow", "LoginScreen"), "let store: StoreOf<LoginFeature>", content=VIEW_CONTENT)
        self.assertTrue(any("leaf view takes a store" in line for line in leaf))
        self.assertEqual(screen, [])

    def test_an_ad_hoc_binding_beside_a_store_is_found(self):
        content = VIEW_CONTENT + "let store: StoreOf<A>\n"
        found = lines_of(VIEW_FILE.replace("LoginRow", "LoginScreen"), "Binding(get: { x }, set: { _ in })", content=content)
        self.assertTrue(any("ad hoc Binding" in line for line in found))

    def test_a_new_view_file_outside_views_is_found(self):
        outside = check.check_new_file("Packages/AuthFeature/Sources/AuthFeature/Support/Thing.swift", VIEW_CONTENT + "#Preview {}")
        inside = check.check_new_file(VIEW_FILE, VIEW_CONTENT + "#Preview {}")
        self.assertTrue(any("outside a Views folder" in line for line in outside))
        self.assertEqual(inside, [])


class ViewBaselineTests(unittest.TestCase):
    def test_a_baselined_file_that_now_passes_or_is_gone_is_reported_but_a_violating_one_is_not(self):
        violating = "struct LoginRow: View {\n    @Dependency(\\.date) var date\n}\n"
        clean = "struct LoginRow: View {\n}\n"
        saved = set(check.VIEW_BASELINE)
        check.VIEW_BASELINE.clear()
        check.VIEW_BASELINE.update({VIEW_FILE, "Packages/AuthFeature/Sources/AuthFeature/Views/Gone.swift"})
        try:
            self.assertEqual(check.check_view_baseline({VIEW_FILE: violating}),
                             ["Packages/AuthFeature/Sources/AuthFeature/Views/Gone.swift: no longer needs its view rules allowance"])
            self.assertTrue(any(VIEW_FILE in line for line in check.check_view_baseline({VIEW_FILE: clean})))
        finally:
            check.VIEW_BASELINE.clear()
            check.VIEW_BASELINE.update(saved)


class ExecutableTests(unittest.TestCase):
    def test_only_a_hook_or_shell_script_without_the_bit_fails(self):
        listing = "\n".join((
            "100644 aaa 0\t.githooks/pre-commit",
            "100755 aaa 0\t.githooks/commit-msg",
            "100644 blob aaa\tScripts/run.sh",
            "100644 aaa 0\tScripts/check.py",
        ))
        found = [finding.split(":")[0] for finding in check.check_executable(listing)]
        self.assertEqual(found, [".githooks/pre-commit", "Scripts/run.sh"])


class DiffTests(unittest.TestCase):
    def test_added_lines_carry_their_new_line_numbers(self):
        added = check.parse_diff(DIFF.format(path=SOURCE))
        self.assertEqual(added, {SOURCE: [(4, "let a = 1"), (5, "let b = 2"), (11, "let c = 3")]})

    def test_a_deleted_file_has_no_added_lines(self):
        self.assertEqual(check.parse_diff("--- a/x.swift\n+++ /dev/null\n@@ -1 +0,0 @@\n-gone\n"), {})


class CommentTests(unittest.TestCase):
    def test_a_dash_as_punctuation_in_a_comment_is_found(self):
        lines = ["let a = 1 // a case - the common one", "/// Checks first \u2014 then saves", "// one--two", " * re-read \u2013 twice"]
        self.assertEqual(len(lines_of(SOURCE, *lines)), 4)

    def test_a_file_item_rebuilt_from_another_is_found(self):
        self.assertEqual(len(lines_of(SOURCE, "            supportsThumbnail: item.supportsThumbnail")), 1)

    def test_hyphenated_words_marks_and_docc_items_pass(self):
        lines = ["// a well-known case", "/// Pre-check", "// MARK: - Section", "/// - Parameters:", "///   - name: the file", "// rwx r-x r--"]
        self.assertEqual(lines_of(SOURCE, *lines), [])

    def test_links_and_code_hyphens_pass(self):
        self.assertEqual(lines_of(SOURCE, "// see https://example.com/a-b", "let a = b - c"), [])

    def test_other_files_are_not_swift_comments(self):
        self.assertEqual(lines_of("README.md", "// a-b"), [])


class SourceRuleTests(unittest.TestCase):
    def test_a_raw_string_in_a_view_is_found(self):
        self.assertEqual(len(lines_of(SOURCE, 'Text("Hi")', 'Button("Go") {}', '.navigationTitle("Trash")')), 3)

    def test_a_literal_equal_to_a_ds_token_is_found(self):
        found = lines_of(SOURCE, "static let gap: CGFloat = 16", ".padding(48)", ".frame(width: 1, height: 24)", ".padding(.top, 8)")
        self.assertEqual(len(found), 4)

    def test_tokens_and_other_literals_pass(self):
        self.assertEqual(
            lines_of(SOURCE, "static let gap: CGFloat = .space16", "static let width: CGFloat = 340", "static let columns = 2", ".frame(width: 1)"),
            [],
        )

    def test_the_token_definitions_hold_their_literals(self):
        spacing = "Packages/DesignSystem/Sources/DesignSystem/Essentials/Spacing.swift"
        self.assertEqual(lines_of(spacing, "    static let space40: CGFloat = 40"), [])

    def test_a_symbol_name_outside_iconkit_is_found(self):
        self.assertEqual(len(lines_of(SOURCE, 'Image(systemName: "trash")', 'Label(L10n.Trash.title, systemImage: "trash")')), 2)
        self.assertEqual(lines_of("Packages/DesignSystem/Sources/DesignSystem/Essentials/IconKit.swift", 'Image(systemName: "trash")'), [])

    def test_an_indented_preview_counts_as_a_preview(self):
        content = "#if os(macOS)\n    struct A {}\n    #Preview {\n        Text(\"Hi\")\n    }\n#endif\n"
        self.assertEqual(check.check_lines(SOURCE, [(4, '        Text("Hi")')], content, []), [])

    def test_localized_and_symbol_strings_pass(self):
        self.assertEqual(lines_of(SOURCE, "Text(L10n.Trash.title)", 'Text(verbatim: "%")', "Image(IconKit.trash)"), [])

    def test_a_raw_string_in_a_preview_or_test_passes(self):
        content = "struct A {}\n#Preview {\n    Text(\"Hi\")\n}\n"
        self.assertEqual(check.check_lines(SOURCE, [(3, 'Text("Hi")')], content, []), [])
        self.assertEqual(lines_of(TEST, 'Text("Hi")'), [])
        self.assertEqual(lines_of("Packages/A/Sources/A/BrowsePreviews.swift", 'Text("Hi")'), [])

    def test_a_stored_loading_flag_is_found_but_a_computed_one_is_not(self):
        found = lines_of(SOURCE, "var isLoading = false", "public var hasLoaded: Bool", "var isLoading: Bool { phase.isLoading }")
        self.assertEqual(len(found), 2)

    def test_a_suffixed_loading_flag_is_found(self):
        found = lines_of(SOURCE, "var isLoadingMore = false", "var isLoadingMore: Bool { morePhase == .loading }")
        self.assertEqual(len(found), 1)

    def test_a_bool_not_named_as_a_question_is_found(self):
        found = lines_of(SOURCE, "let enabled: Bool", "public var showThumbnails: Bool?", "@State private var dirty: Bool = false")
        self.assertEqual(len(found), 3)

    def test_a_bool_named_as_a_question_passes(self):
        lines = ["let isEnabled: Bool", "var hasItems: Bool", "let shouldShowThumbnails: Bool?", "let supportsThumbnail: Bool"]
        self.assertEqual(lines_of(SOURCE, *lines), [])

    def test_a_negated_platform_check_is_found(self):
        self.assertEqual(len(lines_of(SOURCE, "#if !os(macOS)", "#if os(iOS)")), 1)

    def test_a_literal_with_a_shared_home_is_found(self):
        lines = ["let day = 86400", "let hour = 60 * 60", 'text.joined(separator: " \u00b7 ")', "if response.statusCode == 401 {"]
        self.assertEqual(len(lines_of(SOURCE, *lines)), 4)

    def test_the_shared_constants_and_other_numbers_pass(self):
        lines = ["let day = TimeInterval.day", "let bytes = 3_600_000", "let year = 1 ... 3650", "case 401:"]
        self.assertEqual(lines_of(SOURCE, *lines), [])

    def test_byte_streaming_is_found(self):
        self.assertEqual(len(lines_of(SOURCE, "let (bytes, _) = try await session.bytes(for: request)")), 1)

    def test_a_raw_right_click_in_a_ui_test_is_found(self):
        self.assertEqual(len(lines_of("NextExplorerUITests/MacTrashUITests.swift", "row.rightClick()")), 1)

    def test_a_right_click_in_the_mac_helpers_or_a_string_passes(self):
        self.assertEqual(lines_of(check.MAC_UI_HELPERS, "openMenu({ row.rightClick() }, until: item)"), [])
        self.assertEqual(lines_of("NextExplorerUITests/MacTrashUITests.swift", 'let hint = ".rightClick()"'), [])


def flags_in(source, added):
    lines = [(number, text) for number, text in enumerate(source.splitlines(), start=1) if number in added]
    return check.check_flag_clusters(SOURCE, lines, source)


class WholeTreeFlagTests(unittest.TestCase):
    CLUSTER = "struct Model {\n    var isBusy = false\n    var isOpen = false\n}\n"
    SOURCE_PATH = "Packages/A/Sources/A/Model.swift"

    def test_a_cluster_that_is_not_allowed_is_found(self):
        findings = check.check_all_flags({self.SOURCE_PATH: self.CLUSTER})
        self.assertEqual(len([f for f in findings if "holds isBusy, isOpen" in f]), 1)

    def test_an_allowance_nothing_uses_is_found(self):
        findings = check.check_all_flags({})
        self.assertEqual(len(findings), len(check.INDEPENDENT_FLAGS))


class FlagClusterTests(unittest.TestCase):
    STATE = "struct State {\n    var isSaving = false\n    var isDone: Bool\n    var name: String\n}\n"
    VIEW = "struct Row: View {\n    @State private var isOpen = false\n    @State private var isHovered = false\n    var body: some View { EmptyView() }\n}\n"

    def test_a_second_owned_flag_is_found(self):
        self.assertEqual(len(flags_in(self.STATE, {3})), 1)
        self.assertEqual(len(flags_in(self.VIEW, {2, 3})), 2)

    def test_a_type_whose_brace_is_on_a_later_line_is_still_counted(self):
        wrapped = "struct State: Equatable,\n    Sendable\n{\n    var isSaving = false\n    var isDone: Bool\n}\n"
        self.assertEqual(len(flags_in(wrapped, {4, 5})), 2)

    def test_a_single_flag_or_an_untouched_cluster_passes(self):
        self.assertEqual(flags_in("struct State {\n    var isSaving = false\n}\n", {2}), [])
        self.assertEqual(flags_in(self.STATE, {4}), [])

    def test_view_inputs_and_wrappers_are_not_owned_flags(self):
        source = (
            "struct Row: View {\n    let isSelected: Bool\n    var isCompact = false\n"
            "    @Binding var isPresented: Bool\n    @AppStorage(\"k\") private var isOn = true\n"
            "    @State private var isHovered = false\n}\n"
        )
        self.assertEqual(flags_in(source, set(range(1, 8))), [])

    def test_computed_static_and_nested_type_flags_are_kept_apart(self):
        source = (
            "struct Outer {\n    var isOpen = false\n    var isAnyOpen: Bool { isOpen }\n"
            "    static var isDebug = false\n    struct Inner {\n        var isLocked = false\n    }\n}\n"
        )
        self.assertEqual(flags_in(source, set(range(1, 9))), [])

    def test_wire_models_and_data_packages_pass(self):
        model = "struct Share: Codable {\n    var isPublic: Bool\n    var isExpired: Bool\n}\n"
        self.assertEqual(flags_in(model, {2, 3}), [])
        lines = [(2, "    var isPublic = false"), (3, "    var isExpired = false")]
        source = "struct Share {\n    var isPublic = false\n    var isExpired = false\n}\n"
        self.assertEqual(check.check_flag_clusters("Packages/CoreModels/Sources/CoreModels/Share.swift", lines, source), [])

    def test_component_gallery_demos_pass(self):
        lines = [(2, "    @State private var isOpen = false"), (3, "    @State private var isHovered = false")]
        path = "Packages/DesignSystem/Sources/DesignSystem/Playground/Gallery.swift"
        self.assertEqual(check.check_flag_clusters(path, lines, self.VIEW), [])

    def test_braces_in_strings_do_not_end_a_type(self):
        source = 'struct State {\n    var title = "}"\n    var isOpen = false\n    var isBusy = false\n}\n'
        self.assertEqual(len(flags_in(source, {4})), 1)


class SecretTests(unittest.TestCase):
    def test_key_material_is_found_anywhere(self):
        found = lines_of("fastlane/Fastfile", "-----BEGIN " + "PRIVATE KEY-----", "Auth" + "Key_ABCDE12345.p8", "token ghp_" + "a" * 36)
        self.assertEqual(len(found), 3)

    def test_an_issuer_id_is_found(self):
        self.assertEqual(len(lines_of("x.rb", "issuer" + '_id: "12345678-1234-1234-1234-123456789012"')), 1)

    def test_a_signing_file_is_found_unless_it_is_a_test_fixture(self):
        self.assertEqual(len(check.check_new_file("fastlane/key.p8", "")), 1)
        self.assertEqual(check.check_new_file("Packages/N/Tests/NTests/Fixtures/client.p12", ""), [])


class DenylistTests(unittest.TestCase):
    def test_a_denylisted_term_is_found_in_any_case(self):
        self.assertEqual(len(lines_of("a.swift", "// Made By Acme", denylist=["ACME"])), 1)

    def test_no_denylist_finds_nothing(self):
        self.assertEqual(lines_of("a.swift", "let acme = 1"), [])

    def test_an_exempt_prefix_is_skipped(self):
        self.assertEqual(lines_of("RULES.md", "acme", denylist=["acme", "!RULES.md"]), [])
        self.assertEqual(lines_of(".notes/a.md", "acme", denylist=["acme", "!.notes/"]), [])
        self.assertEqual(len(lines_of("README.md", "acme", denylist=["acme", "!RULES.md"])), 1)

    def test_an_exempt_prefix_is_not_a_commit_message_term(self):
        self.assertEqual(check.check_commit_message("NXTIOS-0150: A\n\nsee RULES.md\n", ["!rules.md"]), [])


class SizeTests(unittest.TestCase):
    VIEW = "struct TrashView: View {\n" + "\n" * 420

    def test_a_view_file_crossing_the_limit_fails(self):
        self.assertEqual(len(check.check_size(SOURCE, "struct TrashView: View {}\n", self.VIEW)), 1)

    def test_an_oversized_view_file_that_does_not_grow_passes(self):
        self.assertEqual(check.check_size(SOURCE, self.VIEW, self.VIEW), [])
        self.assertEqual(check.check_size(SOURCE, self.VIEW, self.VIEW[:-5]), [])

    def test_an_oversized_view_file_that_grows_fails(self):
        self.assertEqual(len(check.check_size(SOURCE, self.VIEW, self.VIEW + "\n")), 1)

    def test_a_test_file_crossing_its_limit_fails(self):
        test = "Packages/A/Tests/ATests/TrashTests.swift"
        self.assertEqual(len(check.check_size(test, "", "struct TrashTests {\n" + "\n" * 620)), 1)
        self.assertEqual(check.check_size(test, "", "struct TrashTests {\n" + "\n" * 500), [])

    def test_a_large_non_view_file_passes(self):
        self.assertEqual(check.check_size(SOURCE, None, "struct Reducer {\n" + "\n" * 500), [])


class PreviewTests(unittest.TestCase):
    def test_a_new_view_without_a_preview_fails(self):
        self.assertEqual(len(check.check_new_file(SOURCE, "struct TrashRow: View {}\n")), 1)

    def test_a_new_view_with_a_preview_passes(self):
        self.assertEqual(check.check_new_file(SOURCE, "struct TrashRow: View {}\n#Preview { TrashRow() }\n"), [])

    def test_conformance_lists_count(self):
        self.assertEqual(len(check.check_new_file(SOURCE, "struct A: Equatable, View {}\n")), 1)


class CommitMessageTests(unittest.TestCase):
    def test_a_good_message_passes(self):
        self.assertEqual(check.check_commit_message("NXTIOS-0150: Trash lists items\n\nWhy it matters.\n", []), [])

    def test_a_bad_subject_and_missing_body_fail(self):
        self.assertEqual(len(check.check_commit_message("fix stuff\n", [])), 2)

    def test_git_comment_lines_are_ignored(self):
        self.assertEqual(check.check_commit_message("NXTIOS-0150: A\n\nB\n# Please enter\n", []), [])

    def test_co_author_and_generator_lines_fail(self):
        for line in ("Co-Authored-By: Someone <a@b.c>", "Generated with a tool"):
            self.assertEqual(len(check.check_commit_message(f"NXTIOS-0150: A\n\nB\n\n{line}\n", [])), 1, line)

    def test_a_denylisted_term_fails(self):
        self.assertEqual(len(check.check_commit_message("NXTIOS-0150: A\n\nlike Acme does\n", ["acme"])), 1)


class BranchTests(unittest.TestCase):
    def test_branch_names(self):
        for name in ("feature/NXTIOS-0150-trash", "main", "release/1.2.1", ""):
            self.assertEqual(check.check_branch(name), [], name)
        for name in ("feature/trash", "fix/NXTIOS-0150-trash", "feature/NXTIOS-0150-Trash"):
            self.assertEqual(len(check.check_branch(name)), 1, name)


class MovedFileTests(unittest.TestCase):
    def test_a_moved_file_is_its_old_self_not_a_new_file(self):
        import os
        import subprocess
        import tempfile

        view = "import SwiftUI\n\nstruct Row: View {\n    var body: some View {\n        // A hyphen-ated comment\n        Text(\"x\")\n    }\n}\n"
        with tempfile.TemporaryDirectory() as temp:
            def git(*args):
                return subprocess.run(["git", *args], cwd=temp, capture_output=True, text=True, check=True).stdout

            git("init", "-q")
            git("config", "user.email", "t@example.com")
            git("config", "user.name", "t")
            pathlib.Path(temp, "Row.swift").write_text(view)
            git("add", "-A")
            git("commit", "-qm", "base")
            os.makedirs(os.path.join(temp, "Views"))
            git("mv", "Row.swift", "Views/Row.swift")
            git("add", "-A")
            real_root = check.ROOT
            check.ROOT = pathlib.Path(temp)
            try:
                statuses = check.changed_files(["--cached"])
            finally:
                check.ROOT = real_root
        self.assertEqual(statuses, {"Views/Row.swift": ("M", "Row.swift")})



class IndexIsolationTests(unittest.TestCase):
    def test_the_comment_check_leaves_the_callers_index_alone(self):
        import os
        import subprocess
        import tempfile

        with tempfile.TemporaryDirectory() as temp:
            def git(*args):
                return subprocess.run(["git", *args], cwd=temp, capture_output=True, text=True, check=True).stdout

            git("init", "-q")
            (pathlib.Path(temp) / "Scripts").mkdir()
            (pathlib.Path(temp) / "Scripts/comment-baseline.json").write_text("{}")
            (pathlib.Path(temp) / "Scripts/check-comments.py").write_text("")
            (pathlib.Path(temp) / ".swiftlint.yml").write_text("")
            (pathlib.Path(temp) / "A.swift").write_text("let a = 1\n")
            git("add", "-A")
            index = pathlib.Path(git("rev-parse", "--absolute-git-dir").strip()) / "index"
            before = index.read_bytes()
            real_root, real_index = check.ROOT, os.environ.get("GIT_INDEX_FILE")
            check.ROOT = pathlib.Path(temp)
            os.environ["GIT_INDEX_FILE"] = str(index)
            try:
                check.check_comments(["A.swift"], None)
            finally:
                check.ROOT = real_root
                if real_index is None:
                    os.environ.pop("GIT_INDEX_FILE")
                else:
                    os.environ["GIT_INDEX_FILE"] = real_index
            self.assertEqual(index.read_bytes(), before)


class PackageMapTests(unittest.TestCase):
    MANIFESTS = ["Packages/FilesArchive/Package.swift", "Packages/FilesArchiveReader/Package.swift"]

    def test_a_longer_name_does_not_cover_a_missing_package(self):
        document = "`FilesArchive` in prose\n| `FilesArchiveReader` | Reads zip |\n"
        self.assertEqual(
            check.check_package_map(self.MANIFESTS, document), ["docs/ARCHITECTURE.md: FilesArchive has no row"]
        )

    def test_a_row_whose_package_is_gone_is_reported(self):
        document = "| `FilesArchive` | a |\n| `FilesArchiveReader` | b |\n| `Gone` | c |\n"
        self.assertEqual(
            check.check_package_map(self.MANIFESTS, document),
            ["docs/ARCHITECTURE.md: Gone has a row but no package"],
        )


if __name__ == "__main__":
    unittest.main()
