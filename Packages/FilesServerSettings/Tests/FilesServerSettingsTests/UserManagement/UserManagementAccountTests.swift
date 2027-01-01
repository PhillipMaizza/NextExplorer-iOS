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
struct UserManagementAccountTests: UserManagementTestSupport {
    let calls = LockIsolated<[Call]>([])
    let listCalls = LockIsolated(0)
    let featureCalls = LockIsolated(0)
    let volumeLoads = LockIsolated<[String]>([])

    @Test
    func savingTheProfileSendsTheTrimmedFieldsThenUpdatesTheUserAndToasts() async {
        let user = makeUser(id: "2")
        let updated = User(id: "2", username: TestUser.user2, email: TestUser.newEmail, displayName: TestValue.renamed)
        let store = makeStore(loadedState([user], detail: "2"), updateUser: { updated })

        await store
            .send(.detail(.presented(.binding(.set(\.editDisplayName, "  Renamed  "))))) {
                $0.detail?.editDisplayName = "  Renamed  "
            }
        await store
            .send(.detail(.presented(.binding(.set(\.editEmail, " new@example.com "))))) {
                $0.detail?.editEmail = " new@example.com "
            }
        await store.send(.detail(.presented(.saveProfileButtonTapped))) { $0.detail?.running.insert(.savingProfile) }
        let merged = updated.withListFields(from: user)
        await store.receive(\.detail.presented.profileResponse.success) {
            $0.detail?.running.remove(.savingProfile)
            $0.detail?.user = merged
            $0.detail?.editDisplayName = TestValue.renamed
            $0.detail?.editEmail = TestUser.newEmail
        }
        await store.receive(\.detail.presented.delegate.updated) { $0.users[id: "2"] = merged }
        await store.receive(\.detail.presented.delegate.toast) {
            $0.toast = DSToastNotice(L10n.UserManagement.toastProfileUpdated, serial: 1)
        }
        #expect(calls.value == [.updateUser(
            id: "2",
            request: UpdateUserRequest(
                email: TestUser.newEmail,
                username: TestUser.user2,
                displayName: TestValue.renamed
            )
        )])
        #expect(store.state.detail?.isProfileDirty == false)
    }

    @Test
    func aProfileSaveFailureShowsTheServerMessageAndKeepsTheEdits() async {
        let store = makeStore(loadedState([makeUser(id: "2")], detail: "2"), updateUser: {
            throw FilesClientError.serverMessage(statusCode: 409, message: TestFailure.emailInUse)
        })

        await store
            .send(.detail(.presented(.binding(.set(\.editEmail, TestUser.dupeEmail))))) {
                $0.detail?.editEmail = TestUser.dupeEmail
            }
        await store.send(.detail(.presented(.saveProfileButtonTapped))) { $0.detail?.running.insert(.savingProfile) }
        await store.receive(\.detail.presented.profileResponse.failure) {
            $0.detail?.running.remove(.savingProfile)
            $0.detail?.failure = .init(operation: .savingProfile, message: TestFailure.emailInUse)
        }
        #expect(store.state.detail?.editEmail == TestUser.dupeEmail)
    }

    struct ProfileEditCase: Sendable {
        let username: String
        let email: String
        let usernameError: String?
        let emailError: String?
        let isSaveEnabled: Bool
    }

    @Test(
        "A profile save needs a username and a well shaped email",
        arguments: [
            ProfileEditCase(
                username: "renamed",
                email: TestUser.user2Email,
                usernameError: nil,
                emailError: nil,
                isSaveEnabled: true
            ),
            ProfileEditCase(
                username: TestValue.blank, email: TestUser.user2Email,
                usernameError: L10n.UserManagement.errorUsernameRequired, emailError: nil, isSaveEnabled: false
            ),
            ProfileEditCase(
                username: TestUser.user2, email: "",
                usernameError: nil, emailError: L10n.UserManagement.errorEmailRequired, isSaveEnabled: false
            ),
            ProfileEditCase(
                username: TestUser.user2, email: "broken@",
                usernameError: nil, emailError: L10n.UserManagement.errorEmailInvalid, isSaveEnabled: false
            ),
            ProfileEditCase(
                username: TestUser.user2,
                email: TestUser.user2Email,
                usernameError: nil,
                emailError: nil,
                isSaveEnabled: false
            ),
        ]
    )
    func profileValidationGatesTheSave(_ testCase: ProfileEditCase) async {
        let unchanged = makeUser(id: "2")
        let store = makeStore(loadedState([unchanged], detail: "2"), updateUser: { unchanged })

        if testCase.username != TestUser.user2 {
            await store
                .send(.detail(.presented(.binding(.set(\.editUsername, testCase.username))))) {
                    $0.detail?.editUsername = testCase.username
                }
        }
        if testCase.email != TestUser.user2Email {
            await store
                .send(.detail(.presented(.binding(.set(\.editEmail, testCase.email))))) {
                    $0.detail?.editEmail = testCase.email
                }
        }

        #expect(store.state.detail?.profileUsernameError == testCase.usernameError)
        #expect(store.state.detail?.profileEmailError == testCase.emailError)
        #expect(store.state.detail?.isProfileSaveEnabled == testCase.isSaveEnabled)
        if !testCase.isSaveEnabled {
            await store.send(.detail(.presented(.saveProfileButtonTapped)))
            #expect(calls.value.isEmpty)
        }
    }

    @Test
    func grantingAdminAsksFirstThenSendsTheRolesAndToasts() async {
        let user = makeUser(id: "2")
        let promoted = User(
            id: "2",
            username: TestUser.user2,
            email: TestUser.user2Email,
            displayName: TestUser.user2Name,
            roles: [TestRole.admin],
            authMethods: user.authMethods
        )
        let store = makeStore(loadedState([user], detail: "2"), updateUser: { promoted })

        await store.send(.detail(.presented(.grantAdminButtonTapped))) { $0.detail?.userToGrantAdmin = user }
        #expect(calls.value.isEmpty)
        await store.send(.detail(.presented(.grantAdminConfirmed))) {
            $0.detail?.userToGrantAdmin = nil
            $0.detail?.running.insert(.updatingRoles)
        }
        await store.receive(\.detail.presented.rolesResponse.success) {
            $0.detail?.running.remove(.updatingRoles)
            $0.detail?.user = promoted
        }
        await store.receive(\.detail.presented.delegate.updated) { $0.users[id: "2"] = promoted }
        await store.receive(\.detail.presented.delegate.toast) {
            $0.toast = DSToastNotice(L10n.UserManagement.toastAdminGranted, serial: 1)
        }
        #expect(calls.value == [.updateUser(id: "2", request: UpdateUserRequest(roles: [TestRole.admin]))])
    }

    @Test
    func grantingAdminKeepsTheUsersOtherRolesSorted() async {
        let editor = User(id: "2", username: TestUser.user2, email: TestUser.user2Email, roles: ["viewer", "editor"])
        let promoted = User(
            id: "2",
            username: TestUser.user2,
            email: TestUser.user2Email,
            roles: [TestRole.admin, "editor", "viewer"]
        )
        let store = makeStore(loadedState([editor], detail: "2"), updateUser: { promoted })

        await store.send(.detail(.presented(.grantAdminButtonTapped))) { $0.detail?.userToGrantAdmin = editor }
        await store.send(.detail(.presented(.grantAdminConfirmed))) {
            $0.detail?.userToGrantAdmin = nil
            $0.detail?.running.insert(.updatingRoles)
        }
        await store.receive(\.detail.presented.rolesResponse.success) {
            $0.detail?.running.remove(.updatingRoles)
            $0.detail?.user = promoted
        }
        await store.receive(\.detail.presented.delegate.updated) { $0.users[id: "2"] = promoted }
        await store.receive(\.detail.presented.delegate.toast) {
            $0.toast = DSToastNotice(L10n.UserManagement.toastAdminGranted, serial: 1)
        }
        #expect(calls.value == [.updateUser(
            id: "2",
            request: UpdateUserRequest(roles: [TestRole.admin, "editor", "viewer"])
        )])
    }

    @Test
    func cancellingTheGrantAdminConfirmationLeavesTheUserUntouched() async {
        let user = makeUser(id: "2")
        let store = makeStore(loadedState([user], detail: "2"), updateUser: { user })

        await store.send(.detail(.presented(.grantAdminButtonTapped))) { $0.detail?.userToGrantAdmin = user }
        await store.send(.detail(.presented(.grantAdminCancelled))) { $0.detail?.userToGrantAdmin = nil }
        await store.send(.detail(.presented(.grantAdminConfirmed)))
        #expect(calls.value.isEmpty)
    }

    @Test
    func grantingAdminIsANoOpForAUserWhoIsAlreadyAdmin() async {
        let store = makeStore(loadedState([makeUser(id: "2", admin: true)], detail: "2"))

        await store.send(.detail(.presented(.grantAdminButtonTapped)))
        #expect(calls.value.isEmpty)
    }

    @Test
    func grantingAdminIsIgnoredWhileARoleUpdateIsRunning() async {
        var state = loadedState([makeUser(id: "2")], detail: "2")
        state.detail?.running.insert(.updatingRoles)
        let store = makeStore(state)

        await store.send(.detail(.presented(.grantAdminButtonTapped)))
        #expect(calls.value.isEmpty)
    }

    @Test
    func aGrantAdminServerFailureIsSurfacedInTheDetailBanner() async {
        let user = makeUser(id: "2")
        let store = makeStore(loadedState([user], detail: "2"), updateUser: {
            throw FilesClientError.serverMessage(statusCode: 403, message: TestFailure.adminRequired)
        })

        await store.send(.detail(.presented(.grantAdminButtonTapped))) { $0.detail?.userToGrantAdmin = user }
        await store.send(.detail(.presented(.grantAdminConfirmed))) {
            $0.detail?.userToGrantAdmin = nil
            $0.detail?.running.insert(.updatingRoles)
        }
        await store.receive(\.detail.presented.rolesResponse.failure) {
            $0.detail?.running.remove(.updatingRoles)
            $0.detail?.failure = .init(operation: .updatingRoles, message: TestFailure.adminRequired)
        }
    }

    @Test
    func deletingAUserRemovesItFromTheListAndClosesItsDetail() async {
        let user = makeUser(id: "2")
        let store = makeStore(loadedState([makeUser(id: "1", admin: true), user], detail: "2"), deleteUser: {})

        await store.send(.detail(.presented(.deleteUserButtonTapped(user)))) { $0.detail?.userToDelete = user }
        await store.send(.detail(.presented(.deleteUserConfirmed))) {
            $0.detail?.userToDelete = nil
            $0.detail?.running = [.removingUser]
        }
        await store.receive(\.detail.presented.deleteUserResponse) { $0.detail?.running = [] }
        await store.receive(\.detail.presented.delegate.deleted) {
            $0.users.remove(id: "2")
            $0.detail = nil
            $0.toast = DSToastNotice(L10n.UserManagement.toastUserRemoved, serial: 1)
        }
        #expect(calls.value == [.deleteUser(id: "2")])
    }

    @Test
    func deletingAnotherUserKeepsTheOpenDetail() async {
        let other = makeUser(id: "3")
        let store = makeStore(loadedState([makeUser(id: "2"), other], detail: "2"), deleteUser: {})

        await store.send(.detail(.presented(.deleteUserButtonTapped(other)))) { $0.detail?.userToDelete = other }
        await store.send(.detail(.presented(.deleteUserConfirmed))) {
            $0.detail?.userToDelete = nil
            $0.detail?.running = [.removingUser]
        }
        await store.receive(\.detail.presented.deleteUserResponse) { $0.detail?.running = [] }
        await store.receive(\.detail.presented.delegate.deleted) {
            $0.users.remove(id: "3")
            $0.toast = DSToastNotice(L10n.UserManagement.toastUserRemoved, serial: 1)
        }
        await store.receive(\.detail.presented.listAnswered) { $0.detail?.otherUsers = [] }
        #expect(store.state.detailUserID == "2")
    }

    @Test
    func cancellingADeleteLeavesTheListAlone() async {
        let user = makeUser(id: "2")
        let store = makeStore(loadedState([user], detail: "2"), deleteUser: {})

        await store.send(.detail(.presented(.deleteUserButtonTapped(user)))) { $0.detail?.userToDelete = user }
        await store.send(.detail(.presented(.deleteUserCancelled))) { $0.detail?.userToDelete = nil }
        await store.send(.detail(.presented(.deleteUserConfirmed)))
        #expect(calls.value.isEmpty)
    }

    @Test
    func aLastAdminDeleteFailureIsSurfacedInTheDetailBanner() async {
        let admin = makeUser(id: "1", admin: true)
        let store = makeStore(loadedState([admin], detail: "1"), deleteUser: {
            throw FilesClientError.serverMessage(statusCode: 400, message: "Cannot remove the last admin.")
        })

        await store.send(.detail(.presented(.deleteUserButtonTapped(admin)))) { $0.detail?.userToDelete = admin }
        await store.send(.detail(.presented(.deleteUserConfirmed))) {
            $0.detail?.userToDelete = nil
            $0.detail?.running = [.removingUser]
        }
        await store.receive(\.detail.presented.deleteUserResponse) {
            $0.detail?.running = []
            $0.detail?.failure = .init(operation: .removingUser, message: "Cannot remove the last admin.")
        }
        #expect(store.state.users[id: "1"] == admin)
        #expect(store.state.phase.errorMessage == nil)
    }
}
