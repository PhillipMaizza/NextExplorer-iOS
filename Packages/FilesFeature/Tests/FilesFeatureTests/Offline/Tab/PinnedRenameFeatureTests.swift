import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct PinnedRenameFeatureTests {
    private let root = OfflinePinnedRoot(path: "\(SampleName.media)/\(SampleName.reportPDF)", isDirectory: false)

    private func makeStore(
        rename: @escaping @Sendable (URL, FileItem, String) async throws -> FileItem = { _, item, _ in item }
    ) -> TestStoreOf<PinnedRenameFeature> {
        TestStore(initialState: PinnedRenameFeature.State(serverURL: BrowseTestSupport.serverURL)) {
            PinnedRenameFeature()
        } withDependencies: {
            $0.filesClient.renameItem = rename
        }
    }

    @Test("A rename sends the new name to the server for the pinned path and reports the renamed item")
    func renamesOnTheServer() async {
        let renamed = FileItem(
            name: SampleName.photos,
            path: SampleName.media,
            dateModified: MockDate.date,
            size: 0,
            kind: ""
        )
        let store = makeStore { _, item, name in
            #expect(item.id == root.path)
            #expect(name == SampleName.photos)
            return renamed
        }

        await store.send(.renameButtonTapped(root)) { $0.target = root }
        await store.send(.renameConfirmed("  \(SampleName.photos)  ")) { $0.phase = .loading }
        await store.receive(\.renameResponse.success) {
            $0.target = nil
            $0.phase = .idle
        }
        await store.receive(.delegate(.renamed(from: root.path, to: renamed)))
    }

    @Test("A rename the server accepted still moves the pin when the sheet was dismissed meanwhile")
    func dismissedSheetStillMovesThePin() async {
        let renamed = FileItem(
            name: SampleName.photos,
            path: SampleName.media,
            dateModified: MockDate.date,
            size: 0,
            kind: ""
        )
        let gate = AsyncGate()
        let store = makeStore { _, _, _ in
            try await gate.wait()
            return renamed
        }

        await store.send(.renameButtonTapped(root)) { $0.target = root }
        await store.send(.renameConfirmed(SampleName.photos)) { $0.phase = .loading }
        await store.send(.binding(.set(\.target, nil))) { $0.target = nil }
        gate.open()
        await store.receive(\.renameResponse.success) { $0.phase = .idle }
        await store.receive(.delegate(.renamed(from: root.path, to: renamed)))
    }

    @Test("A failed rename closes the sheet and tells the tab why")
    func failureIsReported() async {
        let store = makeStore { _, _, _ in throw FilesClientError.offline }

        await store.send(.renameButtonTapped(root)) { $0.target = root }
        await store.send(.renameConfirmed(SampleName.photos)) { $0.phase = .loading }
        await store.receive(\.renameResponse.failure) {
            $0.target = nil
            $0.phase = .idle
        }
        await store.receive(.delegate(.failed(FilesClientError.offline.userMessage)))
    }

    @Test("A blank name, or the name it already has, closes the sheet without asking the server", arguments: [
        "",
        "   ",
        SampleName.reportPDF,
    ])
    func unchangedNameDoesNothing(name: String) async {
        let store = makeStore { _, _, _ in
            Issue.record("The server must not be asked")
            throw FilesClientError.offline
        }

        await store.send(.renameButtonTapped(root)) { $0.target = root }
        await store.send(.renameConfirmed(name)) { $0.target = nil }
    }

    @Test("Cancelling the sheet forgets the item")
    func cancelling() async {
        let store = makeStore()

        await store.send(.renameButtonTapped(root)) { $0.target = root }
        await store.send(.renameCancelled) { $0.target = nil }
    }

    @Test("Confirming with no sheet open does nothing")
    func confirmingWithoutASheet() async {
        let store = makeStore()
        await store.send(.renameConfirmed(SampleName.photos))
    }
}

@Suite(.isolatedDependencies)
@MainActor
struct OfflineTabPinnedRenameTests {
    private let root = OfflinePinnedRoot(path: "\(SampleName.media)/\(SampleName.reportPDF)", isDirectory: false)
    private let renamed = FileItem(
        name: SampleName.photos,
        path: SampleName.media,
        dateModified: MockDate.date,
        size: 0,
        kind: ""
    )

    @Test("A renamed pinned item moves its pin to the new name")
    func renamedItemMovesItsPin() async {
        let store = TestStore(initialState: OfflineTabFeature.State(serverURL: BrowseTestSupport.serverURL)) {
            OfflineTabFeature()
        }

        await store.send(.pinnedRename(.delegate(.renamed(from: root.path, to: renamed))))
        await store.receive(.delegate(.offlineUnpinRequested(path: root.path)))
        await store.receive(.delegate(.offlinePinRequested([renamed])))
    }

    @Test("A failed pinned rename shows its reason")
    func failureShowsItsReason() async {
        let store = TestStore(initialState: OfflineTabFeature.State(serverURL: BrowseTestSupport.serverURL)) {
            OfflineTabFeature()
        }

        await store.send(.pinnedRename(.delegate(.failed(FilesClientError.offline.userMessage)))) {
            $0.actionErrorMessage = FilesClientError.offline.userMessage
        }
    }
}
