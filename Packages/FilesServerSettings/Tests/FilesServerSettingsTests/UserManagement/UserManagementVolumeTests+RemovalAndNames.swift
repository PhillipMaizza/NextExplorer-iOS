import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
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

        await store
            .send(.detail(.presented(.volumes(.removeVolumeButtonTapped(projects))))) {
                $0.detail?.volumes.volumeToRemove = projects
            }
        await store.send(.detail(.presented(.volumes(.removeVolumeConfirmed)))) {
            $0.detail?.volumes.volumeToRemove = nil
            $0.detail?.volumes.removingVolumeIDs = [TestETag.first]
        }
        await store
            .send(.detail(.presented(.volumes(.removeVolumeButtonTapped(projects))))) {
                $0.detail?.volumes.volumeToRemove = projects
            }
        await store
            .send(.detail(.presented(.volumes(.removeVolumeConfirmed)))) { $0.detail?.volumes.volumeToRemove = nil }
        gate.open()
        await store.receive(\.detail.presented.volumes.removeVolumeResponse) {
            $0.detail?.volumes.removingVolumeIDs = []
            $0.detail?.volumes.volumes.remove(id: TestETag.first)
        }
        await store.receive(\.detail.presented.volumes.delegate.toast)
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
        var sheet = UserVolumesFeature.VolumeSheetState(userID: "2")
        sheet.label = label
        sheet.selectedPath = TestPath.mntMedia
        #expect(sheet.isSubmitEnabled == isAccepted)
        #expect((sheet.labelError == nil) == isAccepted)
    }

    @Test
    func aVolumeCannotRepeatAnotherVolumesNameOrFolder() {
        var sheet = UserVolumesFeature.VolumeSheetState(userID: "2", otherVolumes: [projects])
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

        await store
            .send(.detail(.presented(.volumes(.removeVolumeButtonTapped(projects))))) {
                $0.detail?.volumes.volumeToRemove = projects
            }
        await store.send(.detail(.presented(.volumes(.removeVolumeConfirmed)))) {
            $0.detail?.volumes.volumeToRemove = nil
            $0.detail?.volumes.removingVolumeIDs = [TestETag.first]
        }
        await store.send(.userButtonTapped("3"))
        await store.receive(\.detail.presented.switchedTo) {
            var switched = detailState(of: second, in: state)
            switched.volumes.removingVolumeIDs = [TestETag.first]
            $0.detail = switched
        }
        gate.open()
        await store.receive(\.detail.presented.volumes.removeVolumeResponse) {
            $0.detail?.volumes.removingVolumeIDs = []
        }
        await store.finish()
    }
}

extension UserManagementVolumeTests {
    @Test
    func aFolderListingThatFailsKeepsTheSheetAndSaysSo() async {
        var state = loadedState([makeUser(id: "2")], detail: "2")
        state.detail?.volumes.sheet = UserVolumesFeature.VolumeSheetState(userID: "2")
        let store = TestStore(initialState: state) {
            UserManagementFeature()
        } withDependencies: {
            $0.filesClient.browseAdminDirectories = { _, _ in throw FilesClientError.offline }
        }

        await store
            .send(.detail(.presented(.volumes(.volumeBrowseRequested(nil))))) {
                $0.detail?.volumes.sheet?.browsePhase = .loading
            }
        await store.receive(\.detail.presented.volumes.volumeBrowseFailed) {
            $0.detail?.volumes.sheet?.browsePhase = .failed(FilesClientError.offline.userMessage)
        }
    }
}

extension UserManagementVolumeTests {
    @Test
    func editingAVolumeGoesThroughUpdateNotAdd() async {
        let saved = UserVolume(
            id: TestETag.first,
            userId: "2",
            label: TestValue.renamed,
            path: TestPath.srvProjects,
            accessMode: .readonly
        )
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects]),
            updateVolume: { saved }
        )

        let sheet = UserVolumesFeature.VolumeSheetState(
            userID: "2",
            editingVolumeID: TestETag.first,
            label: TestFolder.projects,
            selectedPath: TestPath.srvProjects,
            accessMode: .readwrite
        )
        await store
            .send(.detail(.presented(.volumes(.editVolumeButtonTapped(projects))))) { $0.detail?.volumes.sheet = sheet }
        await store
            .send(.detail(.presented(.volumes(.binding(.set(\.volumeLabel, TestValue.renamed)))))) {
                $0.detail?.volumes.sheet?.label = TestValue.renamed
            }
        await store
            .send(.detail(.presented(.volumes(.binding(.set(\.volumeAccessMode, .readonly)))))) {
                $0.detail?.volumes.sheet?.accessMode = .readonly
            }
        await store
            .send(.detail(.presented(.volumes(.volumeSubmitButtonTapped)))) {
                $0.detail?.volumes.sheet?.isSubmitting = true
            }
        await store.receive(\.detail.presented.volumes.volumeResponse.success) {
            $0.detail?.volumes.sheet = nil
            $0.detail?.volumes.volumes[id: TestETag.first] = saved
        }
        await store.receive(\.detail.presented.volumes.delegate.toast)
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeSaved }
        let update = Call.updateVolume(userID: "2", volumeID: TestETag.first, label: TestValue.renamed, mode: .readonly)
        #expect(calls.value == [update])
    }
}
