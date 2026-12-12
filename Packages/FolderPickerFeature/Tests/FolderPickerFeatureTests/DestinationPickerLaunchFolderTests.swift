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
        finishLoad(&state, folders: [folder(SampleName.photos, path: path), file(TestFile.aText, path: path)])
        return state
    }

    @Test("A selected folder is the one picked, without opening it")
    func selectedFolderIsPicked() async {
        let store = TestStore(initialState: loadedState(at: SampleName.media)) {
            DestinationPickerFeature()
        }
        let photos = folder(SampleName.photos, path: SampleName.media)

        await store.send(.rowSelected(photos.id)) {
            $0.selectedFolderPath = photos.id
            $0.highlightedRow = photos.id
        }
        await store.send(.confirmButtonTapped)
        await store.receive(.delegate(.confirmed(destination: photos.id)))
    }

    @Test("With nothing selected the folder on screen is picked")
    func folderOnScreenIsPicked() async {
        let store = TestStore(initialState: loadedState(at: SampleName.media)) {
            DestinationPickerFeature()
        }

        await store.send(.confirmButtonTapped)
        await store.receive(.delegate(.confirmed(destination: SampleName.media)))
    }

    @Test("A volume can be picked from the top, but the top itself cannot")
    func volumeAtTheTop() async {
        let store = TestStore(initialState: loadedState(at: "")) {
            DestinationPickerFeature()
        }
        #expect(!store.state.canConfirm)

        await store.send(.rowSelected(SampleName.photos)) {
            $0.selectedFolderPath = SampleName.photos
            $0.highlightedRow = SampleName.photos
        }
        #expect(store.state.canConfirm)
        await store.send(.rowSelected(TestFile.aText)) {
            $0.selectedFolderPath = nil
            $0.highlightedRow = TestFile.aText
        }
        #expect(!store.state.canConfirm)
    }
}
