import ComposableArchitecture
import CoreModels
@testable import FilesServerSettings
import FilesSupportTestSupport
import FolderPickerFeature
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UserVolumesFolderPickerTests {
    @Test("The picker opens beside the folder in the field, and its folder fills the field")
    func choosingAFolder() async {
        var state = UserVolumesFeature.State(serverURL: SettingsTestSupport.serverURL, userID: "2")
        state.sheet = UserVolumesFeature.VolumeSheetState(userID: "2", otherVolumes: [])
        state.sheet?.selectedPath = TestPath.srvMedia
        let store = TestStore(initialState: state) { UserVolumesFeature() }
        let picker = DestinationPickerFeature.State(
            serverURL: SettingsTestSupport.serverURL,
            serverFolderStartingAt: TestPath.srv
        )

        await store.send(.volumeFolderButtonTapped) { $0.folderPicker = picker }
        await store.send(.folderPicker(.presented(.delegate(.cancelled)))) { $0.folderPicker = nil }
        await store.send(.volumeFolderButtonTapped) { $0.folderPicker = picker }
        await store.send(.folderPicker(.presented(.delegate(.confirmed(destination: TestPath.srvProjects))))) {
            $0.folderPicker = nil
        }
        await store.receive(\.volumePathSelected) {
            $0.sheet?.selectedPath = TestPath.srvProjects
            $0.sheet?.label = SampleName.projects.lowercased()
        }
    }
}
