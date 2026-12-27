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
                $0.uuid = .constant(TestID.uuid())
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
                $0.uuid = .constant(TestID.uuid())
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

        @Test
        func aTappedVersionOpensAndClosingItDropsTheCopy() async throws {
            let store = Self.store {
                $0.uuid = .constant(TestID.uuid())
                $0.filesClient.downloadVersion = { _, _, _, destination in try Data().write(to: destination) }
            }
            await load(store, Self.file(TestFile.aText))
            let version = try #require(store.state.history?.versions.first)

            await store.send(.versionTapped(version)).finish()

            let viewed = try #require(store.state.viewedVersion)
            #expect(viewed.version == version)
            #expect(store.state.openingVersionID == nil)
            await store.send(.viewedVersionClosed).finish()
            #expect(store.state.viewedVersion == nil)
            #expect(!FileManager.default.fileExists(atPath: viewed.url.path))
        }

        @Test
        func anOpenedVersionTakesTheScreenAndEndsTheSpinner() async {
            let viewed = ViewedVersion(version: Self.sampleVersion, url: URL(fileURLWithPath: TestPath.tmpDownloads))
            var state = VersionsFeature.State()
            state.openingVersionID = Self.sampleVersion.id
            let store = TestStore(initialState: state) { VersionsFeature() }

            await store.send(.versionTapped(Self.sampleVersion))
            await store.send(.versionOpened(viewed)) {
                $0.openingVersionID = nil
                $0.viewedVersion = viewed
            }
        }

        @Test
        func aVersionThatArrivesAfterAnotherFileOpenedStaysClosedAndItsCopyGoes() async throws {
            let (gate, release) = AsyncStream<Void>.makeStream()
            let written = LockIsolated<URL?>(nil)
            let store = Self.store {
                $0.uuid = .constant(TestID.uuid())
                $0.filesClient.downloadVersion = { _, _, _, destination in
                    for await _ in gate {}
                    try Data().write(to: destination)
                    written.setValue(destination)
                }
            }
            await load(store, Self.file(TestFile.aText))
            let version = try #require(store.state.history?.versions.first)

            let opening = store.send(.versionTapped(version))
            await load(store, Self.file(TestFile.bText))
            release.finish()
            await opening.finish()

            #expect(store.state.viewedVersion == nil)
            #expect(store.state.openingVersionID == nil)
            let copy = try #require(written.value)
            #expect(!FileManager.default.fileExists(atPath: copy.path))
        }

        @Test
        func aVersionThatCannotBeOpenedSaysSoAndCanBeTappedAgain() async throws {
            let store = Self.store {
                $0.uuid = .constant(TestID.uuid())
                $0.filesClient.downloadVersion = { _, _, _, _ in throw FilesClientError.offline }
            }
            await load(store, Self.file(TestFile.aText))
            let version = try #require(store.state.history?.versions.first)

            await store.send(.versionTapped(version)).finish()

            #expect(store.state.openingVersionID == nil)
            #expect(store.state.viewedVersion == nil)
            #expect(store.state.errorMessage?.hasPrefix(L10n.Archive.openFailed) == true)
            await store.send(.noticeDismissed).finish()
            #expect(store.state.errorMessage == nil)
        }

        @Test
        func restoringFromTheOpenVersionClosesItThenAsks() async {
            let clock = TestClock()
            var state = VersionsFeature.State()
            state.viewedVersion = ViewedVersion(
                version: Self.sampleVersion,
                url: URL(fileURLWithPath: "\(TestPath.tmpDownloads)\(TestID.name())/copy.txt")
            )
            let store = TestStore(initialState: state) { VersionsFeature() } withDependencies: {
                $0.continuousClock = clock
            }

            await store.send(.viewedVersionRestoreTapped)
            await store.receive(.viewedVersionClosed) { $0.viewedVersion = nil }
            await clock.advance(by: BrowseFeature.Constants.previewActionSettleDelay)
            await store.receive(.restorePrompted(Self.sampleVersion))
            await store.receive(.restoreButtonTapped(Self.sampleVersion)) {
                $0.dialog = .restore(Self.sampleVersion, target: nil)
            }
        }
    #endif

    @Test(
        "A preset dialog stays open while other dialogs are dismissed, and its own kind closes it",
        arguments: [
            DialogCase(name: "restore", dialog: .restore(sampleVersion, target: nil)),
            DialogCase(name: "rename", dialog: .rename(sampleVersion, draft: "draft")),
            DialogCase(name: "delete", dialog: .delete(sampleVersion)),
            DialogCase(name: "delete all", dialog: .deleteAll([sampleVersion.id])),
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
        #expect(projection(of: .deleteAll([Self.sampleVersion.id])) == Projection(
            restore: false, delete: false, rename: nil, text: false, replacement: false, deleteAll: true
        ))
    }
}
