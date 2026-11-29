import ComposableArchitecture
import CoreModels
@testable import FolderPickerFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct DestinationPickerLaunchFolderTests: DestinationPickerTestHelpers {
    private func loadedState(at path: String) -> DestinationPickerFeature.State {
        var state = DestinationPickerFeature.State(serverURL: serverURL, launchFolderStartingAt: path)
        finishLoad(&state, folders: [folder(TestFolder.photos, path: path), file(TestFile.aText, path: path)])
        return state
    }

    @Test("A selected folder is the one picked, without opening it")
    func selectedFolderIsPicked() async {
        let store = TestStore(initialState: loadedState(at: TestFolder.media)) {
            DestinationPickerFeature()
        }
        let photos = folder(TestFolder.photos, path: TestFolder.media)

        await store.send(.rowSelected(photos.id)) { $0.selectedFolderPath = photos.id }
        await store.send(.confirmTapped)
        await store.receive(.delegate(.confirmed(destination: photos.id)))
    }

    @Test("With nothing selected the folder on screen is picked")
    func folderOnScreenIsPicked() async {
        let store = TestStore(initialState: loadedState(at: TestFolder.media)) {
            DestinationPickerFeature()
        }

        await store.send(.confirmTapped)
        await store.receive(.delegate(.confirmed(destination: TestFolder.media)))
    }

    @Test("A volume can be picked from the top, but the top itself cannot")
    func volumeAtTheTop() async {
        let store = TestStore(initialState: loadedState(at: "")) {
            DestinationPickerFeature()
        }
        #expect(!store.state.canConfirm)

        await store.send(.rowSelected(TestFolder.photos)) { $0.selectedFolderPath = TestFolder.photos }
        #expect(store.state.canConfirm)
        await store.send(.rowSelected(TestFile.aText)) { $0.selectedFolderPath = nil }
        #expect(!store.state.canConfirm)
    }
}
