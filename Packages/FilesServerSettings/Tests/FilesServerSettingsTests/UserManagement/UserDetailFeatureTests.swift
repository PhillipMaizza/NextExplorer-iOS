import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UserDetailFeatureTests {
    typealias Store = TestStoreOf<UserDetailFeature>

    let user = User(
        id: "2",
        username: TestUser.jane,
        email: TestUser.janeEmail,
        displayName: TestUser.janeName,
        roles: []
    )
    let other = User(id: "3", username: "joe", email: TestUser.joeEmail, displayName: "Joe", roles: [])
    let failure = FilesClientError.serverMessage(statusCode: 409, message: "Nope")

    func makeState(
        user: User? = nil,
        isOwnAccount: Bool = false
    ) -> UserDetailFeature.State {
        UserDetailFeature.State(
            serverURL: SettingsTestSupport.serverURL,
            user: user ?? self.user,
            otherUsers: [other],
            isOwnAccount: isOwnAccount
        )
    }

    func makeStore(
        _ state: UserDetailFeature.State,
        configure: (inout FilesClient) -> Void = { _ in }
    ) -> Store {
        TestStore(initialState: state) {
            UserDetailFeature()
        } withDependencies: {
            configure(&$0.filesClient)
        }
    }

    @Test
    func theFormIsSeededFromTheUserAndTracksUnsavedEdits() async {
        let store = makeStore(makeState())

        #expect(store.state.editDisplayName == TestUser.janeName)
        #expect(!store.state.isProfileDirty)
        await store.send(.binding(.set(\.editUsername, "jane2"))) { $0.editUsername = "jane2" }
        #expect(store.state.isProfileDirty)
        #expect(store.state.isProfileSaveEnabled)
    }

    @Test
    func duplicateAndBlankFieldsBlockTheSave() async {
        let store = makeStore(makeState())

        await store.send(.binding(.set(\.editUsername, "JOE"))) { $0.editUsername = "JOE" }
        #expect(store.state.profileUsernameError == L10n.UserManagement.errorUsernameTaken)
        await store.send(.binding(.set(\.editEmail, TestUser.joeEmail))) { $0.editEmail = TestUser.joeEmail }
        #expect(store.state.profileEmailError == L10n.UserManagement.errorEmailTaken)
        await store.send(.binding(.set(\.editEmail, "bad"))) { $0.editEmail = "bad" }
        #expect(store.state.profileEmailError == L10n.UserManagement.errorEmailInvalid)
        await store.send(.binding(.set(\.editEmail, " "))) { $0.editEmail = " " }
        #expect(store.state.profileEmailError == L10n.UserManagement.errorEmailRequired)
        await store.send(.binding(.set(\.editUsername, " "))) { $0.editUsername = " " }
        #expect(store.state.profileUsernameError == L10n.UserManagement.errorUsernameRequired)
        #expect(!store.state.isProfileSaveEnabled)
        await store.send(.saveProfileButtonTapped)
    }

    @Test
    func savingTheProfileSendsTrimmedFieldsAndReportsTheUser() async {
        let calls = LockIsolated<[UpdateUserRequest]>([])
        let saved = User(id: "2", username: "jane2", email: TestUser.newEmail, displayName: "Jay", roles: [])
        let store = makeStore(makeState()) { client in
            client.updateUser = { _, _, request in
                calls.withValue { $0.append(request) }
                return saved
            }
        }

        await store.send(.binding(.set(\.editDisplayName, " Jay "))) { $0.editDisplayName = " Jay " }
        await store.send(.binding(.set(\.editUsername, "jane2"))) { $0.editUsername = "jane2" }
        await store.send(.binding(.set(\.editEmail, TestUser.newEmail))) { $0.editEmail = TestUser.newEmail }
        await store.send(.saveProfileButtonTapped) { $0.running.insert(.savingProfile) }
        await store.receive(\.profileResponse.success) {
            $0.running.remove(.savingProfile)
            $0.user = saved
            $0.editDisplayName = "Jay"
        }
        await store.receive(\.delegate.updated)
        await store.receive(\.delegate.toast)
        #expect(calls.value == [UpdateUserRequest(email: TestUser.newEmail, username: "jane2", displayName: "Jay")])
    }

    @Test
    func aProfileSaveFailureShowsTheMessageAndKeepsTheEdits() async {
        let failure = failure
        let store = makeStore(makeState()) { $0.updateUser = { _, _, _ in throw failure } }

        await store.send(.binding(.set(\.editUsername, "jane2"))) { $0.editUsername = "jane2" }
        await store.send(.saveProfileButtonTapped) { $0.running.insert(.savingProfile) }
        await store.receive(\.profileResponse.failure) {
            $0.running.remove(.savingProfile)
            $0.failure = .init(operation: .savingProfile, message: failure.userMessage)
        }
        #expect(store.state.editUsername == "jane2")
    }

    @Test
    func grantingAdminAsksFirstThenSendsTheRoles() async {
        let calls = LockIsolated<[UpdateUserRequest]>([])
        let promoted = User(id: "2", username: TestUser.jane, email: TestUser.janeEmail, roles: [TestRole.admin])
        let store = makeStore(makeState()) { client in
            client.updateUser = { _, _, request in
                calls.withValue { $0.append(request) }
                return promoted
            }
        }

        await store.send(.grantAdminButtonTapped) { $0.userToGrantAdmin = user }
        await store.send(.grantAdminCancelled) { $0.userToGrantAdmin = nil }
        await store.send(.grantAdminConfirmed)
        await store.send(.grantAdminButtonTapped) { $0.userToGrantAdmin = user }
        await store.send(.grantAdminConfirmed) {
            $0.userToGrantAdmin = nil
            $0.running.insert(.updatingRoles)
        }
        await store.receive(\.rolesResponse.success) {
            $0.running.remove(.updatingRoles)
            $0.user = promoted
        }
        await store.receive(\.delegate.updated)
        await store.receive(\.delegate.toast)
        #expect(calls.value == [UpdateUserRequest(roles: [TestRole.admin])])
    }

    @Test
    func grantingAdminIsIgnoredForAnAdminOrWhileRunning() async {
        let admin = User(id: "2", username: TestUser.jane, email: TestUser.janeEmail, roles: [TestRole.admin])
        let adminStore = makeStore(makeState(user: admin))
        await adminStore.send(.grantAdminButtonTapped)

        var running = makeState()
        running.running.insert(.updatingRoles)
        running.userToGrantAdmin = user
        let runningStore = makeStore(running)
        await runningStore.send(.grantAdminButtonTapped)
        await runningStore.send(.grantAdminConfirmed) { $0.userToGrantAdmin = nil }
    }

    @Test
    func aGrantFailureShowsTheMessage() async {
        let failure = failure
        let store = makeStore(makeState()) { $0.updateUser = { _, _, _ in throw failure } }

        await store.send(.grantAdminButtonTapped) { $0.userToGrantAdmin = user }
        await store.send(.grantAdminConfirmed) {
            $0.userToGrantAdmin = nil
            $0.running.insert(.updatingRoles)
        }
        await store.receive(\.rolesResponse.failure) {
            $0.running.remove(.updatingRoles)
            $0.failure = .init(operation: .updatingRoles, message: failure.userMessage)
        }
    }

    @Test
    func releasingALockRunsAtOnce() async {
        let calls = LockIsolated<[UserSecurityReset]>([])
        let locked = User(id: "2", username: TestUser.jane, email: TestUser.janeEmail, lockedUntil: MockDate.date)
        let store = makeStore(makeState(user: locked)) { client in
            client.resetUserSecurity = { _, _, reset in calls.withValue { $0.append(reset) } }
        }

        await store.send(.securityResetButtonTapped(.lock)) { $0.securityResetToConfirm = .lock }
        #expect(!store.state.isConfirmingSecurityReset)
        await store.receive(\.securityResetConfirmed) {
            $0.securityResetToConfirm = nil
            $0.running.insert(.resettingSecurity)
        }
        await store.receive(\.securityResetResponse) {
            $0.running.remove(.resettingSecurity)
            $0.user = locked.afterReset(.lock)
        }
        await store.receive(\.delegate.updated)
        await store.receive(\.delegate.toast)
        #expect(calls.value == [.lock])
    }

    @Test
    func aPasskeyResetAsksFirstAndCanBeCancelled() async {
        let store = makeStore(makeState()) { $0.resetUserSecurity = { _, _, _ in } }

        await store.send(.securityResetButtonTapped(.passkeys)) { $0.securityResetToConfirm = .passkeys }
        #expect(store.state.isConfirmingSecurityReset)
        await store.send(.securityResetCancelled) { $0.securityResetToConfirm = nil }
        await store.send(.securityResetConfirmed)
        await store.send(.securityResetButtonTapped(.passkeys)) { $0.securityResetToConfirm = .passkeys }
        await store.send(.securityResetConfirmed) {
            $0.securityResetToConfirm = nil
            $0.running.insert(.resettingSecurity)
        }
        await store.receive(\.securityResetResponse) { $0.running.remove(.resettingSecurity) }
        await store.receive(\.delegate.updated)
        await store.receive(\.delegate.toast)
    }

    @Test
    func aSecurityResetFailureShowsTheMessage() async {
        let failure = failure
        let store = makeStore(makeState()) { $0.resetUserSecurity = { _, _, _ in throw failure } }

        await store.send(.securityResetButtonTapped(.twoFactor)) { $0.securityResetToConfirm = .twoFactor }
        await store.send(.securityResetConfirmed) {
            $0.securityResetToConfirm = nil
            $0.running.insert(.resettingSecurity)
        }
        await store.receive(\.securityResetResponse) {
            $0.running.remove(.resettingSecurity)
            $0.failure = .init(operation: .resettingSecurity, message: failure.userMessage)
        }
    }

    @Test
    func deletingAsksFirstThenReportsTheDeletion() async {
        let calls = LockIsolated<[String]>([])
        let store = makeStore(makeState()) { client in
            client.deleteUser = { _, id in calls.withValue { $0.append(id) } }
        }

        await store.send(.deleteUserButtonTapped(user)) { $0.userToDelete = user }
        await store.send(.deleteUserCancelled) { $0.userToDelete = nil }
        await store.send(.deleteUserConfirmed)
        await store.send(.deleteUserButtonTapped(user)) { $0.userToDelete = user }
        await store.send(.deleteUserConfirmed) {
            $0.userToDelete = nil
            $0.running = [.removingUser]
        }
        await store.receive(\.deleteUserResponse) { $0.running = [] }
        await store.receive(\.delegate.deleted)
        #expect(calls.value == ["2"])
    }

    @Test("A removal already running does not ask again")
    func aRunningRemovalDoesNotAskAgain() async {
        var state = makeState()
        state.running = [.removingUser]
        let store = makeStore(state)

        await store.send(.deleteUserButtonTapped(user))
    }

    @Test
    func aDeleteFailureShowsTheMessage() async {
        let failure = failure
        let store = makeStore(makeState()) { $0.deleteUser = { _, _ in throw failure } }

        await store.send(.deleteUserButtonTapped(user)) { $0.userToDelete = user }
        await store.send(.deleteUserConfirmed) {
            $0.userToDelete = nil
            $0.running = [.removingUser]
        }
        await store.receive(\.deleteUserResponse) {
            $0.running = []
            $0.failure = .init(operation: .removingUser, message: failure.userMessage)
        }
    }

    @Test
    func settingAPasswordAsksTheListToOpenItsSheet() async {
        let store = makeStore(makeState())

        await store.send(.setPasswordButtonTapped)
        await store.receive(\.delegate.setPasswordRequested)
    }

    @Test
    func switchingTabsOnlyChangesTheTab() async {
        let store = makeStore(makeState())

        await store.send(.tabChanged(.security)) { $0.tab = .security }
        await store.send(.tabChanged(.volumes)) { $0.tab = .volumes }
    }

    @Test
    func theVolumesChildReportsToastsAndFailuresThroughTheDetail() async {
        let store = makeStore(makeState())

        await store.send(.volumes(.delegate(.toast("Saved"))))
        await store.receive(\.delegate.toast)
        await store.send(.volumes(.delegate(.failed("Broke")))) { $0.failure = .init(
            operation: .removingVolume,
            message: "Broke"
        ) }
    }

    @Test
    func discardingTheProfileDropsTheEditsAndTheFailure() async {
        var state = makeState()
        state.failure = .init(operation: .savingProfile, message: failure.userMessage)
        state.editDisplayName = "Typed"
        let store = makeStore(state)

        await store.send(.discardProfileButtonTapped) {
            $0.failure = nil
            $0.editDisplayName = TestUser.janeName
        }
    }

    @Test
    func reopeningStartsTheScreenOver() async {
        var state = makeState(isOwnAccount: true)
        state.tab = .security
        state.failure = .init(operation: .savingProfile, message: "x")
        state.editDisplayName = "Typed"
        let store = makeStore(state)

        await store.send(.reopened) {
            $0.tab = .profile
            $0.failure = nil
            $0.editDisplayName = TestUser.janeName
        }
    }

    @Test
    func reopeningDoesNotCancelASaveInFlight() async {
        let gate = AsyncGate()
        let user = user
        let store = makeStore(makeState()) { client in
            client.updateUser = { _, _, _ in
                try await gate.wait()
                return user
            }
        }

        await store.send(.binding(.set(\.editUsername, "jane2"))) { $0.editUsername = "jane2" }
        await store.send(.saveProfileButtonTapped) { $0.running.insert(.savingProfile) }
        await store.send(.reopened) { $0.editUsername = TestUser.jane }
        gate.open()
        await store.receive(\.profileResponse.success) { $0.running.remove(.savingProfile) }
        await store.receive(\.delegate.updated)
        await store.receive(\.delegate.toast)
    }
}
