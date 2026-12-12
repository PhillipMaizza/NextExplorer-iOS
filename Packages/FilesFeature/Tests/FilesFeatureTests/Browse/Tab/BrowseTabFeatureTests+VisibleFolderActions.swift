import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

extension BrowseTabFeatureTests {
    @Test("Refresh reloads the top pushed folder and leaves the folders under it alone")
    func refreshVisibleFolderRefreshesTheTopPushedFolder() async {
        let state = makeState(pushing: ["A", TestPath.nestedLetters])
        let id = state.path.ids[1]
        let listing = AsyncGate()
        let store = makeStore(state) { $0.holdFolderListings([TestPath.nestedLetters: listing]) }

        await store.send(.refreshVisibleFolder)
        await store.receive(\.path[id: id].refreshButtonTapped) {
            $0.path[id: id]?.phase = .loading
        }
        await finishPathLoad(store, id: id, listing: listing)
    }

    @Test("New Folder opens the sheet on the top pushed folder")
    func newFolderInVisibleFolderOpensTheSheetOnTheTopPushedFolder() async {
        let state = makeState(pushing: ["A"])
        let id = state.path.ids[0]
        let store = makeStore(state)

        await store.send(.newFolderInVisibleFolder)
        await store.receive(\.path[id: id].newFolderButtonTapped)
        await store.receive(\.path[id: id].newItem.newFolderSheetRequested) {
            $0.path[id: id]?.newItem.nameSheet = .newFolder
        }
    }

    @Test("New Folder and New File do nothing at the root, which is not a writable folder", arguments: [
        BrowseTabFeature.Action.newFolderInVisibleFolder, .newFileInVisibleFolder,
    ])
    func newItemInVisibleFolderDoesNothingAtTheRoot(action: BrowseTabFeature.Action) async {
        let store = makeStore()

        await store.send(action)
    }

    @Test("New File opens the sheet on the top pushed folder and asks the server for its editor extensions")
    func newFileInVisibleFolderOpensTheSheetOnTheTopPushedFolder() async {
        let state = makeState(pushing: ["A"])
        let id = state.path.ids[0]
        let store = makeStore(state) { $0.filesClient.serverFeatures = { _ in throw FilesClientError.offline } }

        await store.send(.newFileInVisibleFolder)
        await store.receive(\.path[id: id].newFileButtonTapped)
        await store.receive(\.path[id: id].newItem.newFileSheetRequested) {
            $0.path[id: id]?.newItem.nameSheet = .newFile
        }
        await store.finish()
    }
}
