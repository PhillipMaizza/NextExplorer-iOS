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

        await store.send(.detail(.presented(.removeVolumeTapped(projects)))) { $0.detail?.volumeToRemove = projects }
        await store.send(.detail(.presented(.removeVolumeConfirmed))) {
            $0.detail?.volumeToRemove = nil
            $0.detail?.removingVolumeIDs = [TestETag.first]
        }
        await store.send(.detail(.presented(.removeVolumeTapped(projects)))) { $0.detail?.volumeToRemove = projects }
        await store.send(.detail(.presented(.removeVolumeConfirmed))) { $0.detail?.volumeToRemove = nil }
        gate.open()
        await store.receive(\.detail.presented.removeVolumeResponse) {
            $0.detail?.removingVolumeIDs = []
            $0.detail?.volumes.remove(id: TestETag.first)
        }
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeRemoved }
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
        var sheet = UserDetailFeature.VolumeSheetState(userID: "2")
        sheet.label = label
        sheet.selectedPath = TestPath.mntMedia
        #expect(sheet.isSubmitEnabled == isAccepted)
        #expect((sheet.labelError == nil) == isAccepted)
    }

    @Test
    func aVolumeCannotRepeatAnotherVolumesNameOrFolder() {
        var sheet = UserDetailFeature.VolumeSheetState(userID: "2", otherVolumes: [projects])
        sheet.label = " Projects "
        sheet.selectedPath = "/srv/projects/"
        #expect(sheet.labelError == L10n.UserDetail.volumeErrorLabelTaken)
        #expect(sheet.pathError == L10n.UserDetail.volumeErrorPathTaken)
        #expect(!sheet.isSubmitEnabled)
        sheet.label = "projects"
        sheet.selectedPath = TestPath.srvMedia
        #expect(sheet.isSubmitEnabled)
    }
}

extension UserManagementVolumeTests {
    @Test
    func aRemovalForAnotherUserNeverReachesTheOpenUser() async {
        let gate = AsyncGate()
        let second = makeUser(id: "3")
        let state = loadedState([makeUser(id: "2"), second], detail: "2", volumes: [projects])
        let store = makeStore(state, removeVolume: { _ in
            try await gate.wait()
            throw FilesClientError.offline
        })

        await store.send(.detail(.presented(.removeVolumeTapped(projects)))) { $0.detail?.volumeToRemove = projects }
        await store.send(.detail(.presented(.removeVolumeConfirmed))) {
            $0.detail?.volumeToRemove = nil
            $0.detail?.removingVolumeIDs = [TestETag.first]
        }
        await store.send(.userTapped("3")) {
            $0.detail = detailState(of: second, in: state)
        }
        gate.open()
        await store.finish()
    }
}

extension UserManagementVolumeTests {
    @Test
    func aFolderListingThatFailsKeepsTheSheetAndSaysSo() async {
        var state = loadedState([makeUser(id: "2")], detail: "2")
        state.detail?.volumeSheet = UserDetailFeature.VolumeSheetState(userID: "2")
        let store = TestStore(initialState: state) {
            UserManagementFeature()
        } withDependencies: {
            $0.filesClient.browseAdminDirectories = { _, _ in throw FilesClientError.offline }
        }

        await store
            .send(.detail(.presented(.volumeBrowseRequested(nil)))) { $0.detail?.volumeSheet?.browsePhase = .loading }
        await store.receive(\.detail.presented.volumeBrowseFailed) {
            $0.detail?.volumeSheet?.browsePhase = .failed(FilesClientError.offline.userMessage)
        }
    }
}
