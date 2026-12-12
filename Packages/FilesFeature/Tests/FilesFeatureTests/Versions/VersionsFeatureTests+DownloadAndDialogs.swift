import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

extension VersionsFeatureTests {
    #if os(iOS)
        @Test
        func aDownloadedVersionGoesToTheShareSheetAndIsDroppedAfter() async throws {
            let written = LockIsolated<URL?>(nil)
            let store = Self.store {
                $0.uuid = .incrementing
                $0.filesClient.downloadVersion = { _, _, _, destination in
                    try Data().write(to: destination)
                    written.setValue(destination)
                }
            }
            await load(store, Self.file(TestFile.aText))
            let version = try #require(store.state.history?.versions.first)

            await store.send(.downloadButtonTapped(version)).finish()

            let url = try #require(written.value)
            #expect(store.state.sharedDownload?.urls == [url])
            #expect(url.lastPathComponent.hasPrefix((TestFile.aText as NSString).deletingPathExtension))
            await store.send(.shareFinished).finish()
            #expect(store.state.sharedDownload == nil)
            #expect(!FileManager.default.fileExists(atPath: url.path))
        }

        @Test
        func aDownloadedVersionOfAFileNamedWithParentFoldersStaysInItsOwnFolder() async throws {
            let destination = LockIsolated<URL?>(nil)
            let store = Self.store {
                $0.uuid = .incrementing
                $0.filesClient.downloadVersion = { _, _, _, url in destination.setValue(url) }
            }
            await load(store, Self.file(Constants.climbingName))
            let version = try #require(store.state.history?.versions.first)

            await store.send(.downloadButtonTapped(version)).finish()

            let url = try #require(destination.value)
            #expect(url.deletingLastPathComponent().deletingLastPathComponent().standardizedFileURL.path
                == FileManager.default.temporaryDirectory.standardizedFileURL.path)
            #expect(url.lastPathComponent.hasPrefix(Constants.climbedBase))
            await store.send(.shareFinished).finish()
        }
    #endif

    @Test(
        "A preset dialog stays open while other dialogs are dismissed, and its own kind closes it",
        arguments: [
            DialogCase(name: "restore", dialog: .restore(sampleVersion, target: nil)),
            DialogCase(name: "rename", dialog: .rename(sampleVersion, draft: "draft")),
            DialogCase(name: "delete", dialog: .delete(sampleVersion)),
            DialogCase(name: "delete all", dialog: .deleteAll),
        ]
    )
    func presettingADialogOpensOnlyThatDialog(_ testCase: DialogCase) async {
        var state = VersionsFeature.State()
        state.dialog = testCase.dialog
        let store = TestStore(initialState: state) { VersionsFeature() }

        for kind in [VersionsDialog.Kind.text, .replace, .picking] where kind != testCase.dialog.kind {
            await store.send(.dialogDismissed(kind))
        }
        #expect(store.state.dialog == testCase.dialog)

        await store.send(.dialogDismissed(testCase.dialog.kind)) { $0.dialog = nil }
    }

    @Test
    func renamingKeepsItsDraftInTheDialog() async {
        let store = TestStore(initialState: VersionsFeature.State()) { VersionsFeature() }

        await store.send(.renameButtonTapped(Self.sampleVersion)) {
            $0.dialog = .rename(Self.sampleVersion, draft: "")
        }
        await store.send(.renameDraftChanged("Final")) {
            $0.dialog = .rename(Self.sampleVersion, draft: "Final")
        }
    }

    @Test
    func aRenameDraftIsCappedToTheLongestLabel() async {
        let store = TestStore(initialState: VersionsFeature.State()) { VersionsFeature() }
        let tooLong = String(repeating: "a", count: FileVersion.maxLabelLength + 5)

        await store.send(.renameButtonTapped(Self.sampleVersion)) {
            $0.dialog = .rename(Self.sampleVersion, draft: "")
        }
        await store.send(.renameDraftChanged(tooLong)) {
            $0.dialog = .rename(Self.sampleVersion, draft: FileVersion.cappedLabel(tooLong))
        }
        #expect(store.state.renameDraft.count == FileVersion.maxLabelLength)
    }
}

extension VersionsFeatureTests {
    private struct Projection: Equatable {
        let restore: Bool
        let delete: Bool
        let rename: String?
        let text: Bool
        let replacement: Bool
        let deleteAll: Bool
    }

    private func projection(of dialog: VersionsDialog?) -> Projection {
        var state = VersionsFeature.State()
        state.dialog = dialog
        return Projection(
            restore: state.versionToRestore != nil,
            delete: state.versionToDelete != nil,
            rename: state.versionToRename == nil ? nil : state.renameDraft,
            text: state.textPreview != nil,
            replacement: state.replacement != nil,
            deleteAll: state.isConfirmingDeleteAll
        )
    }

    @Test("Each open dialog shows up in exactly one of the state's views of it, and no dialog in none")
    func aDialogIsSeenThroughItsOwnProjectionOnly() {
        let none = Projection(
            restore: false,
            delete: false,
            rename: nil,
            text: false,
            replacement: false,
            deleteAll: false
        )
        let preview = VersionTextPreview(id: "v", title: "t", content: "c", isTruncated: false)

        #expect(projection(of: nil) == none)
        #expect(projection(of: .restore(Self.sampleVersion, target: nil)) == Projection(
            restore: true, delete: false, rename: nil, text: false, replacement: false, deleteAll: false
        ))
        #expect(projection(of: .delete(Self.sampleVersion)) == Projection(
            restore: false, delete: true, rename: nil, text: false, replacement: false, deleteAll: false
        ))
        #expect(projection(of: .rename(Self.sampleVersion, draft: "draft")) == Projection(
            restore: false, delete: false, rename: "draft", text: false, replacement: false, deleteAll: false
        ))
        #expect(projection(of: .text(preview)) == Projection(
            restore: false, delete: false, rename: nil, text: true, replacement: false, deleteAll: false
        ))
        #expect(projection(of: .replace(VersionReplacement(version: Self.sampleVersion, targetPath: "a"))) ==
            Projection(
                restore: false,
                delete: false,
                rename: nil,
                text: false,
                replacement: true,
                deleteAll: false
            ))
        #expect(projection(of: .deleteAll) == Projection(
            restore: false, delete: false, rename: nil, text: false, replacement: false, deleteAll: true
        ))
    }
}
