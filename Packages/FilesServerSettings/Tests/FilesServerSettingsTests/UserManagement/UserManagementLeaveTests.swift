import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesServerSettings
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UserManagementLeaveTests: UserManagementTestSupport {
    let calls = LockIsolated<[Call]>([])
    let listCalls = LockIsolated(0)
    let featureCalls = LockIsolated(0)
    let volumeLoads = LockIsolated<[String]>([])

    private func editedState() -> State {
        var state = loadedState([makeUser(id: "2"), makeUser(id: "3")], detail: "2")
        state.detail?.editDisplayName = SampleName.projects
        return state
    }

    @Test("Leaving a user with unsaved edits asks first, and staying keeps them", arguments: [
        (UserManagementFeature.Action.userButtonTapped("3"), UserManagementFeature.LeaveTarget.user("3")),
        (.detailBackButtonTapped, .list),
    ])
    func leavingWithUnsavedEditsAsks(
        leave: UserManagementFeature.Action, target: UserManagementFeature.LeaveTarget
    ) async {
        let store = makeStore(editedState())

        await store.send(leave) { $0.leaving = .asking(target) }
        await store.send(.leaveCancelled) { $0.leaving = nil }

        #expect(store.state.detail?.editDisplayName == SampleName.projects)
    }

    @Test("Discarding the edits opens the user that was chosen")
    func discardingOpensTheChosenUser() async {
        let state = editedState()
        let store = makeStore(state)

        await store.send(.userButtonTapped("3")) { $0.leaving = .asking(.user("3")) }
        await store.send(.leaveDiscardConfirmed) { $0.leaving = nil }
        await store.receive(\.detail.presented.switchedTo) {
            $0.detail = detailState(of: makeUser(id: "3"), in: state)
        }
    }

    @Test("Going back without edits closes the user at once")
    func backWithoutEditsCloses() async {
        let store = makeStore(loadedState([makeUser(id: "2")], detail: "2"))

        await store.send(.detailBackButtonTapped)
        await store.receive(\.detailDismissed) { $0.detail = nil }
    }

    @Test("Saving before leaving waits for the answer, updates the list and then goes back")
    func savingThenLeaves() async {
        let user = makeUser(id: "2")
        let answer = User(
            id: user.id, username: user.username, email: user.email, displayName: SampleName.projects,
            roles: user.roles, authMethods: user.authMethods
        )
        let store = makeStore(editedState(), updateUser: { answer })

        await store.send(.detailBackButtonTapped) { $0.leaving = .asking(.list) }
        await store.send(.leaveSaveConfirmed) { $0.leaving = .saving(.list) }
        await store.receive(\.detail.presented.saveProfileButtonTapped) { $0.detail?.running = [.savingProfile] }
        await store.receive(\.detail.presented.profileResponse.success) {
            $0.detail?.running = []
            $0.detail?.user = answer
        }
        await store.receive(\.detail.presented.delegate.updated) { $0.users[id: "2"] = answer }
        await store.receive(\.detail.presented.delegate.toast) {
            $0.toast = DSToastNotice(L10n.UserManagement.toastProfileUpdated, serial: 1)
            $0.leaving = nil
        }
        await store.receive(\.detailDismissed) { $0.detail = nil }
    }

    @Test("A save that fails before leaving keeps the user open with the edits")
    func failedSaveStays() async {
        let store = makeStore(editedState())

        await store.send(.detailBackButtonTapped) { $0.leaving = .asking(.list) }
        await store.send(.leaveSaveConfirmed) { $0.leaving = .saving(.list) }
        await store.receive(\.detail.presented.saveProfileButtonTapped) { $0.detail?.running = [.savingProfile] }
        await store.receive(\.detail.presented.profileResponse.failure) {
            $0.detail?.running = []
            $0.detail?.failure = .init(operation: .savingProfile, message: FilesClientError.offline.userMessage)
            $0.leaving = nil
        }
        #expect(store.state.detail?.editDisplayName == SampleName.projects)
    }
}
