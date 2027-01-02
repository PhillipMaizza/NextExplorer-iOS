import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
@Suite(.isolatedDependencies)
struct VersionsFeatureTests {
    let serverURL = URL(string: TestHost.exampleURLString)!

    nonisolated static func history(for path: String) -> FileVersionHistory {
        FileVersionHistory(
            isEnabled: true,
            versions: [FileVersion(id: path, size: 1, modifiedAt: MockDate.date, capturedAt: MockDate.date)],
            totalBytes: 1,
            rights: .init(canSee: true, canDownload: true, canRestore: true, canRemove: true)
        )
    }

    static func file(_ name: String) -> FileItem {
        FileItem(name: name, path: TestFolder.docs, dateModified: MockDate.date, size: 1, kind: TestKind.text)
    }

    static func store(
        actions: LockIsolated<[VersionsFeature.Action]> = LockIsolated([]),
        _ prepare: (inout DependencyValues) -> Void = { _ in }
    ) -> StoreOf<VersionsFeature> {
        withDependencies {
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            prepare(&$0)
        } operation: {
            Store(initialState: VersionsFeature.State()) {
                VersionsFeature()
                Reduce { _, action in
                    actions.withValue { $0.append(action) }
                    return .none
                }
            }
        }
    }

    func load(_ store: StoreOf<VersionsFeature>, _ item: FileItem, account: String = TestUser.demo) async {
        await store.send(.loadRequested(item: item, serverURL: serverURL, account: account)).finish()
    }

    @Test
    func aRestoreThatFinishesAfterTheSelectionMovedKeepsTheNewFilesHistory() async throws {
        let (gate, release) = AsyncStream<Void>.makeStream()
        let store = Self.store {
            $0.filesClient.restoreVersion = { _, _, _ in
                for await _ in gate {
                    return
                }
            }
        }
        let first = Self.file(TestFile.aText)
        let second = Self.file(TestFile.bText)

        await load(store, first)
        let version = try #require(store.state.history?.versions.first)
        store.send(.restoreButtonTapped(version))
        let restore = store.send(.restoreConfirmed(version))
        await load(store, second)
        release.yield()
        await restore.finish()

        #expect(store.state.history?.versions.first?.id == second.id)
        #expect(store.state.notice == nil)
    }

    @Test
    func aRestoreRefreshesTheHistoryAndTellsTheListing() async throws {
        let actions = LockIsolated<[VersionsFeature.Action]>([])
        let store = Self.store(actions: actions) { $0.filesClient.restoreVersion = { _, _, _ in } }
        let item = Self.file(TestFile.aText)

        await load(store, item)
        let version = try #require(store.state.history?.versions.first)
        store.send(.restoreButtonTapped(version))
        let restore = store.send(.restoreConfirmed(version))
        await restore.finish()

        #expect(store.state.versionToRestore == nil)
        #expect(store.state.history?.versions.first?.id == item.id)
        #expect(store.state.notice?.message == L10n.FileInfo.versionRestored(item.name))
        #expect(actions.value.contains(.delegate(.filesChanged)))
    }

    @Test
    func viewingATextVersionOpensItsContentInASheet() async throws {
        let store = Self.store {
            $0.filesClient.versionText = { _, _, _ in
                FileVersionText(name: TestFile.aText, size: 4, modifiedAt: MockDate.date, content: "body")
            }
        }
        await load(store, Self.file(TestFile.aText))
        let version = try #require(store.state.history?.versions.first)

        #expect(store.state.canViewText)
        await store.send(.viewTextButtonTapped(version)).finish()

        #expect(store.state.textPreview?.content == "body")
        #expect(store.state.textPreview?.id == version.id)
        #expect(store.state.notice == nil)
    }

    @Test
    func aFailedTextReadShowsTheServerMessageAndNoSheet() async throws {
        let store = Self.store {
            $0.filesClient.versionText = { _, _, _ in
                throw FilesClientError.serverMessage(statusCode: 400, message: "Too large to read as text.")
            }
        }
        await load(store, Self.file(TestFile.aText))
        let version = try #require(store.state.history?.versions.first)

        await store.send(.viewTextButtonTapped(version)).finish()

        #expect(store.state.textPreview == nil)
        #expect(store.state.notice?.message == "Too large to read as text.")
    }

    @Test
    func onlyTextFilesOfferTheirVersionsAsText() async {
        let store = Self.store()
        await load(store, Self.file(TestFile.photo))
        #expect(!store.state.canViewText)
    }

    @Test
    func pickingAFileAsksBeforeReplacingAndThenWritesThroughTheClient() async throws {
        let replaced = LockIsolated<[String]>([])
        let actions = LockIsolated<[VersionsFeature.Action]>([])
        let store = Self.store(actions: actions) {
            $0.filesClient.replaceWithVersion = { _, path, versionID, target in
                replaced.withValue { $0.append("\(path)|\(versionID)|\(target)") }
            }
        }
        let item = Self.file(TestFile.aText)
        await load(store, item)
        let version = try #require(store.state.history?.versions.first)

        store.send(.replaceButtonTapped(version))
        #expect(store.state.replacePicker != nil)

        store.send(.replacePicker(.presented(.delegate(.confirmed(destination: TestPath.docsNotes)))))
        #expect(store.state.replacePicker == nil)
        let replacement = try #require(store.state.replacement)
        #expect(replacement.targetPath == TestPath.docsNotes)
        #expect(replaced.value.isEmpty)

        let change = store.send(.replaceConfirmed(replacement))
        await change.finish()
        #expect(store.state.notice?.message == L10n.FileInfo.versionReplaced(SampleName.notesText))
        #expect(replaced.value == ["\(item.id)|\(version.id)|\(TestPath.docsNotes)"])
        #expect(store.state.replacement == nil)
        #expect(actions.value.contains(.delegate(.filesChanged)))
    }

    @Test
    func cancellingTheFileChooserWritesNothing() async throws {
        let store = Self.store()
        await load(store, Self.file(TestFile.aText))
        let version = try #require(store.state.history?.versions.first)

        store.send(.replaceButtonTapped(version))
        store.send(.replacePicker(.presented(.delegate(.cancelled))))

        #expect(store.state.replacePicker == nil)
        #expect(store.state.replacement == nil)
        #expect(store.state.dialog == nil)
    }

    @Test
    func aFailedReplaceShowsTheServerMessage() async throws {
        let store = Self.store {
            $0.filesClient.replaceWithVersion = { _, _, _, _ in
                throw FilesClientError.serverMessage(
                    statusCode: 400,
                    message: "The file to replace must be an existing file."
                )
            }
        }
        await load(store, Self.file(TestFile.aText))
        let version = try #require(store.state.history?.versions.first)

        await replace(store, version)

        #expect(store.state.notice?.message == "The file to replace must be an existing file.")
    }

    @Test
    func aLongTextVersionIsCutShortAndSaysSo() async throws {
        let long = String(repeating: "a", count: 200_001)
        let store = Self.store {
            $0.filesClient.versionText = { _, _, _ in
                FileVersionText(name: TestFile.aText, size: 200_001, modifiedAt: MockDate.date, content: long)
            }
        }
        await load(store, Self.file(TestFile.aText))
        let version = try #require(store.state.history?.versions.first)

        await store.send(.viewTextButtonTapped(version)).finish()

        #expect(store.state.textPreview?.isTruncated == true)
        #expect(store.state.textPreview?.content.count == 200_000)
    }

    @Test
    func theNextChangeClearsTheStatusMessage() async throws {
        let store = Self.store {
            $0.filesClient.replaceWithVersion = { _, _, _, _ in }
            $0.filesClient.versionText = { _, _, _ in
                FileVersionText(name: TestFile.aText, size: 1, modifiedAt: MockDate.date, content: "x")
            }
            $0.filesClient.updateVersion = { _, _, _, _, _ in
                FileVersion(id: "v", size: 1, modifiedAt: MockDate.date, capturedAt: MockDate.date)
            }
        }
        await load(store, Self.file(TestFile.aText))
        let version = try #require(store.state.history?.versions.first)
        await replace(store, version)
        #expect(store.state.notice != nil)

        let pinning = store.send(.pinToggled(version))
        #expect(store.state.notice == nil)
        await pinning.finish()

        await replace(store, version)
        #expect(store.state.notice != nil)
        store.send(.viewTextButtonTapped(version))
        #expect(store.state.notice == nil)
    }

    private func replace(_ store: StoreOf<VersionsFeature>, _ version: FileVersion) async {
        store.send(.replaceButtonTapped(version))
        store.send(.replacePicker(.presented(.delegate(.confirmed(destination: TestPath.docsNotes)))))
        await store.send(.replaceConfirmed(VersionReplacement(version: version, targetPath: TestPath.docsNotes)))
            .finish()
    }

    enum Constants {
        static let climbingName = "../../Documents/notes.txt"
        static let climbedBase = "notes ("
    }

    struct DialogCase: Sendable, CustomTestStringConvertible {
        let name: String
        let dialog: VersionsDialog

        var testDescription: String {
            name
        }
    }

    nonisolated static let sampleVersion = FileVersion(
        id: "v",
        size: 1,
        modifiedAt: MockDate.date,
        capturedAt: MockDate.date
    )
}
