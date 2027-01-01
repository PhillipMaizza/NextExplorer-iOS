import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import FilesSupport
import Testing
import TestUtils

extension OfflineSelectionFeatureTests {
    @Test
    func aFolderStillBeingSizedIsNeverOverTheFreeSpace() async {
        let docs = folder(TestFolder.docs)
        let store = makeStore {
            $0.filesClient.fetchMetadata = { _, path in Self.folderMetadata(path, totalSize: 5000) }
        }

        await store.send(.selectionToggled(docs)) {
            $0.selection[docs.id] = docs
            $0.estimatingPaths = [docs.id]
        }
        #expect(!isOverFreeSpace(store.state, freeBytes: 1000))
        await store.receive(\.folderSizeResponse) {
            $0.estimatingPaths = []
            $0.folderSizes[docs.id] = 5000
        }
        #expect(isOverFreeSpace(store.state, freeBytes: 1000))
    }

    @Test
    func overFreeSpaceReadsTheStorageAtEveryRender() async {
        let note = file(TestFile.aText, size: 5000)
        let store = makeStore()
        await store.send(.selectionToggled(note)) { $0.selection[note.id] = note }

        #expect(isOverFreeSpace(store.state, freeBytes: 1000))
        #expect(!isOverFreeSpace(store.state, freeBytes: 9000))
        #expect(isOverFreeSpace(store.state, freeBytes: 1000))
    }

    @Test("A file or folder inside a picked folder is counted once")
    func picksInsideAPickedFolderCountOnce() {
        let docs = folder(TestFolder.docs)
        let inner = folder(TestFolder.trips, path: docs.id)
        let note = file(TestFile.aText, path: inner.id, size: 300)
        let sibling = file(TestFile.aText, path: "\(docs.id) 2", size: 20)
        var state = OfflineSelectionFeature.State(serverURL: serverURL)
        state.folderSizes = [docs.id: 5000, inner.id: 1000]
        state.selection = [docs.id: docs, inner.id: inner, note.id: note, sibling.id: sibling]
        #expect(state.estimatedBytes == 5020)

        state.selection[docs.id] = nil
        #expect(state.estimatedBytes == 1020)
    }

    private func isOverFreeSpace(_ state: OfflineSelectionFeature.State, freeBytes: Int64) -> Bool {
        withDependencies { $0.deviceStorage.freeBytes = { freeBytes } } operation: { state.isOverFreeSpace }
    }
}
