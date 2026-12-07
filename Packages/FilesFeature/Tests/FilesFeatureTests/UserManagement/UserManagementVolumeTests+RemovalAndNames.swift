import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

extension UserManagementVolumeTests {
    @Test
    func confirmingTheSameVolumeRemovalTwiceRunsASingleDeleteThatIsNeverCancelled() async {
        let gate = AsyncGate()
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects]),
            removeVolume: { _ in try await gate.wait() }
        )

        await store.send(.removeVolumeTapped(projects)) { $0.volumeToRemove = projects }
        await store.send(.removeVolumeConfirmed) {
            $0.volumeToRemove = nil
            $0.removingVolumeIDs = [TestETag.first]
        }
        await store.send(.removeVolumeTapped(projects)) { $0.volumeToRemove = projects }
        await store.send(.removeVolumeConfirmed) { $0.volumeToRemove = nil }
        gate.open()
        await store.receive(\.removeVolumeResponse) {
            $0.removingVolumeIDs = []
            $0.volumes.remove(id: TestETag.first)
            $0.toast = L10n.UserManagement.toastVolumeRemoved
        }
        #expect(calls.value == [.removeVolume(userID: "2", volumeID: TestETag.first)])
    }

    @Test(arguments: [
        ("Share", false),
        (" VOLUMES ", false),
        (TestPath.personalSpace, false),
        ("Shared", true),
        (SampleName.media, true)
    ])
    func aLabelTheServerKeepsForItselfCannotBeAssigned(label: String, isAccepted: Bool) {
        var sheet = UserManagementFeature.VolumeSheetState(userID: "2")
        sheet.label = label
        sheet.selectedPath = "/mnt/media"
        #expect(sheet.isSubmitEnabled == isAccepted)
        #expect((sheet.labelError == nil) == isAccepted)
    }

    @Test
    func aVolumeCannotRepeatAnotherVolumesNameOrFolder() {
        var sheet = UserManagementFeature.VolumeSheetState(userID: "2", otherVolumes: [projects])
        sheet.label = " Projects "
        sheet.selectedPath = "/srv/projects/"
        #expect(sheet.labelError == L10n.UserDetail.volumeErrorLabelTaken)
        #expect(sheet.pathError == L10n.UserDetail.volumeErrorPathTaken)
        #expect(!sheet.isSubmitEnabled)
        sheet.label = "projects"
        sheet.selectedPath = "/srv/media"
        #expect(sheet.isSubmitEnabled)
    }

    @Test(arguments: [
        DataPhase.loading,
        .loaded,
        .failed(L10n.UserDetail.directoryPickerFailed),
    ])
    func browsePhaseLandsOnTheOpenVolumeSheet(phase: DataPhase) async {
        let store = makeStore(loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: []))

        await store.send(.addVolumeTapped) { $0.volumeSheet = .init(userID: "2") }
        await store.send(.volumeBrowsePhaseChanged(phase)) { $0.volumeSheet?.browsePhase = phase }
    }
}

extension UserManagementVolumeTests {
    @Test
    func aFailedRemovalForAnotherUserNeverShowsItsErrorOnTheOpenUser() async {
        let gate = AsyncGate()
        let store = makeStore(
            loadedState(
                [makeUser(id: "2"), makeUser(id: "3")],
                detail: "2",
                isVolumesEnabled: false,
                volumes: [projects]
            ),
            removeVolume: { _ in
                try await gate.wait()
                throw FilesClientError.offline
            }
        )

        await store.send(.removeVolumeTapped(projects)) { $0.volumeToRemove = projects }
        await store.send(.removeVolumeConfirmed) {
            $0.volumeToRemove = nil
            $0.removingVolumeIDs = [TestETag.first]
        }
        await store.send(.userTapped("3")) {
            $0.detailUserID = "3"
            $0.detailTab = .profile
            $0.volumes = []
            $0.volumesPhase = .idle
            $0.editDisplayName = "User 3"
            $0.editUsername = "user3"
            $0.editEmail = "user3@example.com"
        }
        gate.open()
        await store.receive(\.removeVolumeResponse) { $0.removingVolumeIDs = [] }
    }
}
