import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesTrash
import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct TrashRestoreProgressTests {
    private enum Constants {
        static let halfway = 0.5
    }

    private let result = TrashActionResult(items: [.init(key: "t3", status: .restored, name: SampleName.notesText)])

    private func store(
        configure: (inout DependencyValues) -> Void
    ) -> TestStoreOf<TrashRestoreFeature> {
        TestStore(initialState: TrashRestoreFeature.State(serverURL: TestHost.serverURL)) {
            TrashRestoreFeature()
        } withDependencies: {
            configure(&$0)
        }
    }

    private func pickDestination(_ store: TestStoreOf<TrashRestoreFeature>) async {
        await store.send(.restoreTo(.items(["t3"]), items: [], shareCount: 0)) {
            $0.awaiting = .destination(.init(target: .items(["t3"]), destination: nil, shareCount: 0))
            $0.destinationPicker = DestinationPickerFeature.State(serverURL: TestHost.serverURL, restoringFrom: "")
        }
        await store.send(.destinationPicker(.presented(.delegate(.confirmed(destination: TestPath.filesRestored))))) {
            $0.destinationPicker = nil
            $0.awaiting = nil
            $0.phase = .toFolder(progress: nil)
        }
    }

    @Test("A restore into a folder shows how far the copy is before it reports the result")
    func folderRestoreReportsProgress() async {
        let store = store {
            $0.filesClient.restoreTrash = { _, _, _, _, onProgress in
                onProgress(Constants.halfway)
                return result
            }
        }

        await pickDestination(store)
        await store.receive(\.progressed) { $0.phase = .toFolder(progress: Constants.halfway) }
        await store.receive(\.response.success) {
            $0.phase = .idle
            $0.notice = TrashNotice(title: L10n.Trash.restored(1), reason: nil, kind: .success, sequence: 1)
        }
        await store.receive(.delegate(.finished))
    }

    @Test("A restore the server refuses says why and ends")
    func refusedRestoreReportsTheReason() async {
        let store = store {
            $0.filesClient.restoreTrash = { _, _, _, _, _ in throw FilesClientError.offline }
        }

        await pickDestination(store)
        await store.receive(\.response.failure) {
            $0.phase = .idle
            $0.notice = TrashNotice(
                title: L10n.Error.restoreFailed,
                reason: FilesClientError.offline.userMessage,
                kind: .failure,
                sequence: 1
            )
        }
        await store.receive(.delegate(.finished))
    }

    @Test("Closing the folder picker without an answer drops the request it was asked for")
    func closingThePickerDropsTheRequest() async {
        let store = store { _ in }

        await store.send(.restoreTo(.items(["t3"]), items: [], shareCount: 0)) {
            $0.awaiting = .destination(.init(target: .items(["t3"]), destination: nil, shareCount: 0))
            $0.destinationPicker = DestinationPickerFeature.State(serverURL: TestHost.serverURL, restoringFrom: "")
        }
        await store.send(.destinationPicker(.dismiss)) {
            $0.awaiting = nil
            $0.destinationPicker = nil
        }
    }

    @Test("A second click while a restore runs starts nothing", arguments: [
        TrashRestoreFeature.Action.restore(.items(["t3"]), shareCount: 0),
        .restore(.items(["t3"]), shareCount: 1),
        .restoreTo(.items(["t3"]), items: [], shareCount: 0),
        .undoButtonTapped,
    ])
    func aSecondClickStartsNothing(_ action: TrashRestoreFeature.Action) async {
        var state = TrashRestoreFeature.State(serverURL: TestHost.serverURL)
        state.phase = .inPlace
        state.undoable = TrashRestoreFeature.restoredItems(in: result)
        await TestStore(initialState: state) { TrashRestoreFeature() }.send(action)
    }

    @Test("A late progress report after the restore ended changes nothing")
    func progressAfterEndIsIgnored() async {
        await store { _ in }.send(.progressed(Constants.halfway))
    }
}
