import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UserManagementSwitchTests: UserManagementTestSupport {
    let calls = LockIsolated<[Call]>([])
    let listCalls = LockIsolated(0)
    let featureCalls = LockIsolated(0)
    let volumeLoads = LockIsolated<[String]>([])

    @Test
    func aDeleteStillRunningAfterASwitchRemovesTheUserAndToasts() async {
        let gate = AsyncGate()
        let first = makeUser(id: "2")
        let second = makeUser(id: "3")
        let state = loadedState([first, second], detail: "2")
        let store = makeStore(state, deleteUser: { try await gate.wait() })

        await store.send(.detail(.presented(.deleteUserButtonTapped(first)))) { $0.detail?.userToDelete = first }
        await store.send(.detail(.presented(.deleteUserConfirmed))) { $0.detail?.userToDelete = nil }
        await store.send(.userButtonTapped("3"))
        await store.receive(\.detail.presented.switchedTo) { $0.detail = detailState(of: second, in: state) }
        gate.open()
        await store.receive(\.detail.presented.deleteUserResponse)
        await store.receive(\.detail.presented.delegate.deleted) {
            $0.users.remove(id: "2")
            $0.toast = L10n.UserManagement.toastUserRemoved
        }
        await store.receive(\.detail.presented.listAnswered) { $0.detail?.otherUsers = [] }
        #expect(calls.value == [.deleteUser(id: "2")])
    }

    @Test
    func aVolumeSaveStillRunningAfterASwitchToastsAndStaysOffTheOtherUser() async {
        let gate = AsyncGate()
        let second = makeUser(id: "3")
        let created = media
        let state = loadedState([makeUser(id: "2"), second], detail: "2")
        let store = makeStore(state, addVolume: {
            try await gate.wait()
            return created
        })

        await store.send(.detail(.presented(.volumes(.addVolumeButtonTapped)))) {
            $0.detail?.volumes.sheet = .init(userID: "2")
        }
        await store.send(.detail(.presented(.volumes(.volumePathSelected(TestPath.srvMedia))))) {
            $0.detail?.volumes.sheet?.selectedPath = TestPath.srvMedia
            $0.detail?.volumes.sheet?.label = "media"
        }
        await store
            .send(.detail(.presented(.volumes(.volumeSubmitButtonTapped)))) {
                $0.detail?.volumes.sheet?.isSubmitting = true
            }
        let sheet = store.state.detail?.volumes.sheet
        await store.send(.userButtonTapped("3"))
        await store.receive(\.detail.presented.switchedTo) {
            var switched = detailState(of: second, in: state)
            switched.volumes.sheet = sheet
            $0.detail = switched
        }
        gate.open()
        await store.receive(\.detail.presented.volumes.volumeResponse.success) {
            $0.detail?.volumes.sheet = nil
        }
        await store.receive(\.detail.presented.volumes.delegate.toast)
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeSaved }
    }

    @Test(arguments: [true, false])
    func aLateVolumeSaveLeavesTheNextUsersSheetAlone(succeeds: Bool) async {
        let gate = AsyncGate()
        let second = makeUser(id: "3")
        let created = media
        let state = loadedState([makeUser(id: "2"), second], detail: "2")
        let store = makeStore(state, addVolume: {
            try await gate.wait()
            guard succeeds else { throw FilesClientError.offline }
            return created
        })

        await store.send(.detail(.presented(.volumes(.addVolumeButtonTapped)))) {
            $0.detail?.volumes.sheet = .init(userID: "2")
        }
        await store.send(.detail(.presented(.volumes(.volumePathSelected(TestPath.srvMedia))))) {
            $0.detail?.volumes.sheet?.selectedPath = TestPath.srvMedia
            $0.detail?.volumes.sheet?.label = "media"
        }
        await store.send(.detail(.presented(.volumes(.volumeSubmitButtonTapped)))) {
            $0.detail?.volumes.sheet?.isSubmitting = true
        }
        let sheet = store.state.detail?.volumes.sheet
        await store.send(.userButtonTapped("3"))
        await store.receive(\.detail.presented.switchedTo) {
            var switched = detailState(of: second, in: state)
            switched.volumes.sheet = sheet
            $0.detail = switched
        }
        await store.send(.detail(.presented(.volumes(.volumeSheetDismissed)))) { $0.detail?.volumes.sheet = nil }
        await store.send(.detail(.presented(.volumes(.addVolumeButtonTapped)))) {
            $0.detail?.volumes.sheet = .init(userID: "3")
        }
        gate.open()
        if succeeds {
            await store.receive(\.detail.presented.volumes.volumeResponse.success)
            await store.receive(\.detail.presented.volumes.delegate.toast)
            await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeSaved }
        } else {
            await store.receive(\.detail.presented.volumes.volumeResponse.failure)
        }
    }

    @Test
    func aVolumeRemovalStillRunningAfterASwitchCompletesAndToasts() async {
        let gate = AsyncGate()
        let second = makeUser(id: "3")
        let state = loadedState([makeUser(id: "2"), second], detail: "2", volumes: [projects])
        let store = makeStore(state, removeVolume: { _ in try await gate.wait() })

        await store.send(.detail(.presented(.volumes(.removeVolumeButtonTapped(projects))))) {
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
        await store.receive(\.detail.presented.volumes.delegate.toast)
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeRemoved }
        #expect(calls.value == [.removeVolume(userID: "2", volumeID: TestETag.first)])
    }

    @Test
    func anotherUsersDeleteLeavesTheOpenFormAndItsRunningWorkAlone() async {
        let open = makeUser(id: "2")
        var state = loadedState([open, makeUser(id: "3")], detail: "2")
        state.detail?.editDisplayName = TestValue.renamed
        state.detail?.running = [.savingProfile]
        let store = makeStore(state)

        await store.send(.detail(.presented(.delegate(.deleted("3"))))) {
            $0.users.remove(id: "3")
            $0.toast = L10n.UserManagement.toastUserRemoved
        }
        await store.receive(\.detail.presented.listAnswered) { $0.detail?.otherUsers = [] }
        #expect(store.state.detail?.editDisplayName == TestValue.renamed)
        #expect(store.state.detail?.running == [.savingProfile])
    }

    @Test
    func aDeleteStillRunningWhenARefreshDropsTheOpenUserStillToasts() async {
        let gate = AsyncGate()
        let admin = makeUser(id: "1", admin: true)
        let first = makeUser(id: "2")
        let store = makeStore(
            loadedState([admin, first], detail: "2"),
            users: { [admin] },
            features: { ServerFeatures() },
            deleteUser: { try await gate.wait() }
        )

        await store.send(.detail(.presented(.deleteUserButtonTapped(first)))) { $0.detail?.userToDelete = first }
        await store.send(.detail(.presented(.deleteUserConfirmed))) { $0.detail?.userToDelete = nil }
        await store.send(.refreshRequested)
        await store.receive(\.usersResponse.success) {
            $0.users = [admin]
            $0.detailVisibility = .hidden
        }
        await store.receive(\.featuresResponse)
        #expect(store.state.detailUserID == nil)
        gate.open()
        await store.receive(\.detail.presented.deleteUserResponse)
        await store.receive(\.detail.presented.delegate.deleted) {
            $0.detail = nil
            $0.toast = L10n.UserManagement.toastUserRemoved
        }
    }

    @Test
    func aProfileSaveStillRunningWhenARefreshDropsTheOpenUserStillToasts() async {
        let gate = AsyncGate()
        let admin = makeUser(id: "1", admin: true)
        let first = makeUser(id: "2")
        let store = makeStore(
            loadedState([admin, first], detail: "2"),
            users: { [admin] },
            features: { ServerFeatures() },
            updateUser: {
                try await gate.wait()
                return first
            }
        )

        await store.send(.detail(.presented(.binding(.set(\.editDisplayName, TestValue.renamed))))) {
            $0.detail?.editDisplayName = TestValue.renamed
        }
        await store.send(.detail(.presented(.saveProfileButtonTapped))) { $0.detail?.running.insert(.savingProfile) }
        await store.send(.refreshRequested)
        await store.receive(\.usersResponse.success) {
            $0.users = [admin]
            $0.detailVisibility = .hidden
        }
        await store.receive(\.featuresResponse)
        gate.open()
        await store.receive(\.detail.presented.profileResponse.success) {
            $0.detail?.running.remove(.savingProfile)
            $0.detail?.editDisplayName = TestUser.user2Name
        }
        await store.receive(\.detail.presented.delegate.updated) { $0.users[id: "2"] = first }
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastProfileUpdated }
    }

    @Test
    func aVolumeSaveStillRunningWhenARefreshDropsTheOpenUserStillToasts() async {
        let gate = AsyncGate()
        let admin = makeUser(id: "1", admin: true)
        let created = media
        let store = makeStore(
            loadedState([admin, makeUser(id: "2")], detail: "2"),
            users: { [admin] },
            features: { ServerFeatures() },
            addVolume: {
                try await gate.wait()
                return created
            }
        )

        await store.send(.detail(.presented(.volumes(.addVolumeButtonTapped)))) {
            $0.detail?.volumes.sheet = .init(userID: "2")
        }
        await store.send(.detail(.presented(.volumes(.volumePathSelected(TestPath.srvMedia))))) {
            $0.detail?.volumes.sheet?.selectedPath = TestPath.srvMedia
            $0.detail?.volumes.sheet?.label = "media"
        }
        await store
            .send(.detail(.presented(.volumes(.volumeSubmitButtonTapped)))) {
                $0.detail?.volumes.sheet?.isSubmitting = true
            }
        await store.send(.refreshRequested)
        await store.receive(\.usersResponse.success) {
            $0.users = [admin]
            $0.detailVisibility = .hidden
        }
        await store.receive(\.featuresResponse)
        gate.open()
        await store.receive(\.detail.presented.volumes.volumeResponse.success) {
            $0.detail?.volumes.sheet = nil
            $0.detail?.volumes.volumes[id: "v9"] = created
        }
        await store.receive(\.detail.presented.volumes.delegate.toast)
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeSaved }
    }

    @Test
    func aLaterRefreshListingTheDroppedUserDoesNotBringTheDetailBack() async {
        let admin = makeUser(id: "1", admin: true)
        let first = makeUser(id: "2")
        let answers = LockIsolated([[admin], [admin, first]])
        let store = makeStore(
            loadedState([admin, first], detail: "2"),
            users: { answers.withValue { $0.removeFirst() } },
            features: { ServerFeatures() }
        )

        await store.send(.refreshRequested)
        await store.receive(\.usersResponse.success) {
            $0.users = [admin]
            $0.detailVisibility = .hidden
        }
        await store.receive(\.featuresResponse)
        await store.send(.refreshRequested)
        await store.receive(\.usersResponse.success) { $0.users = [admin, first] }
        await store.receive(\.featuresResponse)
        #expect(store.state.detailUserID == nil)
    }
}
