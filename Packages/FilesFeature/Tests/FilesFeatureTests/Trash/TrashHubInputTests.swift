import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct TrashHubInputTests {
    private let item = TrashItem(id: "t1", name: SampleName.reportPDF)
    private let folder = TrashItem(id: "t2", name: SampleName.photos, isDirectory: true)

    private func makeStore(_ state: TrashFeature.State) -> TestStoreOf<TrashFeature> {
        TestStore(initialState: state) {
            TrashFeature()
        } withDependencies: {
            $0.filesClient.fetchTrash = { _ in TrashListing(isEnabled: true, retentionDays: 30, items: []) }
            $0.filesClient.fetchTrashEntries = { [folder] _, _, path in
                TrashFolderListing(item: folder, path: path, entries: [])
            }
        }
    }

    @Test("Coming back reads a loaded trash again and leaves one that never loaded to its own screen", arguments: [
        DataPhase.idle, .loading,
    ])
    func refreshIfLoadedSkipsAnUnloadedTrash(phase: DataPhase) async {
        var state = TrashFeature.State(serverURL: TestHost.serverURL)
        state.phase = phase
        let store = makeStore(state)

        await store.send(.refreshIfLoaded)
    }

    @Test("A loaded trash is read again")
    func refreshIfLoadedReadsALoadedTrash() async {
        var state = TrashFeature.State(serverURL: TestHost.serverURL)
        state.phase = .loaded
        let store = makeStore(state)

        await store.send(.refreshIfLoaded)
        await store.receive(\.loadResponse.success) { $0.retentionDays = 30 }
    }

    @Test("Up with no folder open does nothing")
    func folderUpWithoutAFolder() async {
        let store = makeStore(TrashFeature.State(serverURL: TestHost.serverURL))

        await store.send(.folderUpRequested)
    }

    @Test("Up inside a subfolder climbs one level, and up at the top closes the folder")
    func folderUpClimbsThenCloses() async {
        var state = TrashFeature.State(serverURL: TestHost.serverURL)
        var open = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        open.path = "Summer"
        state.folder = open
        let store = makeStore(state)

        await store.send(.folderUpRequested)
        await store.receive(\.folder.presented.upButtonTapped) {
            $0.folder?.path = ""
            $0.folder?.phase = .loading
        }
        await store.receive(\.folder.presented.loadResponse) { $0.folder?.phase = .loaded }
        await store.send(.folderUpRequested)
        await store.receive(\.folder.dismiss) { $0.folder = nil }
    }
}
