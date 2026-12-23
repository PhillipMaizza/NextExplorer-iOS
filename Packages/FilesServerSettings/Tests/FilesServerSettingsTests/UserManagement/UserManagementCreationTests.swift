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
struct UserManagementCreationTests: UserManagementTestSupport {
    let calls = LockIsolated<[Call]>([])
    let listCalls = LockIsolated(0)
    let featureCalls = LockIsolated(0)
    let volumeLoads = LockIsolated<[String]>([])

    @Test
    func sheetFieldWritesAreDroppedWhileNoSheetIsOpen() async {
        let admin = makeUser(id: "1", admin: true)
        let store = makeStore(loadedState([admin]), users: { [admin] })

        await store.send(.binding(.set(\.createEmail, TestUser.newEmail)))
        await store.send(.binding(.set(\.createUsername, "newbie")))
        await store.send(.binding(.set(\.createPassword, TestAccount.validPassword)))
        await store.send(.binding(.set(\.isNewUserAdmin, true)))
        await store.send(.binding(.set(\.newPassword, TestAccount.validPassword)))

        #expect(store.state.createEmail.isEmpty)
        #expect(store.state.createUsername.isEmpty)
        #expect(store.state.createPassword.isEmpty)
        #expect(!store.state.isNewUserAdmin)
        #expect(store.state.newPassword.isEmpty)
    }

    @Test
    func creatingAUserSendsTheTrimmedRequestAndAppendsItToTheList() async {
        let admin = makeUser(id: "1", admin: true)
        let created = makeUser(id: "9", password: false)
        let listed = makeUser(id: "9")
        let store = makeStore(loadedState([admin]), users: { [admin, listed] }, createUser: { created })

        await store.send(.createUserButtonTapped) {
            $0.createSheet = .init(takenUsernames: ["user1"], passwordEmails: ["user1@example.com"])
        }
        await store.send(.binding(.set(\.createEmail, TestUser.newEmail))) { $0.createSheet?.email = TestUser.newEmail }
        await store.send(.binding(.set(\.createUsername, "  newbie  "))) { $0.createSheet?.username = "  newbie  " }
        await store
            .send(.binding(.set(\.createPassword, TestAccount.validPassword))) {
                $0.createSheet?.password = TestAccount.validPassword
            }
        await store.send(.binding(.set(\.isNewUserAdmin, true))) { $0.createSheet?.isAdmin = true }
        await store.send(.createSubmitButtonTapped) { $0.createSheet?.phase = .loading }
        await store.receive(\.createResponse.success) {
            $0.createSheet = nil
            $0.users.append(created)
            $0.toast = DSToastNotice(L10n.UserManagement.toastUserCreated, serial: 1)
        }
        await receiveCreatedUserReload(store, created: created, listed: listed)
        #expect(calls.value == [.createUser(CreateUserRequest(
            email: TestUser.newEmail,
            username: "newbie",
            password: TestAccount.validPassword,
            isAdmin: true
        ))])
    }

    @Test(
        "A blank username is sent as no username",
        arguments: ["", TestValue.blank]
    )
    func aBlankUsernameIsOmitted(_ username: String) async {
        let created = makeUser(id: "9", password: false)
        let listed = makeUser(id: "9")
        let store = makeStore(loadedState([]), users: { [listed] }, createUser: { created })

        await store.send(.createUserButtonTapped) { $0.createSheet = .init() }
        await store.send(.binding(.set(\.createEmail, TestUser.newEmail))) { $0.createSheet?.email = TestUser.newEmail }
        if !username.isEmpty {
            await store.send(.binding(.set(\.createUsername, username))) { $0.createSheet?.username = username }
        }
        await store
            .send(.binding(.set(\.createPassword, TestAccount.validPassword))) {
                $0.createSheet?.password = TestAccount.validPassword
            }
        await store.send(.createSubmitButtonTapped) { $0.createSheet?.phase = .loading }
        await store.receive(\.createResponse.success) {
            $0.createSheet = nil
            $0.users.append(created)
            $0.toast = DSToastNotice(L10n.UserManagement.toastUserCreated, serial: 1)
        }
        await receiveCreatedUserReload(store, created: created, listed: listed)
        #expect(calls.value == [.createUser(CreateUserRequest(
            email: TestUser.newEmail,
            username: nil,
            password: TestAccount.validPassword,
            isAdmin: false
        ))])
    }

    private func receiveCreatedUserReload(
        _ store: TestStoreOf<UserManagementFeature>,
        created: User,
        listed: User
    ) async {
        #if os(macOS)
            await store.receive(\.userButtonTapped) {
                let state = $0
                $0.detail = detailState(of: created, in: state)
            }
        #endif
        await store.receive(\.usersResponse.success) {
            $0.users[id: listed.id] = listed
        }
        #if os(macOS)
            await store.receive(\.detail.presented.listAnswered) { $0.detail?.user = listed }
        #endif
        #expect(store.state.users[id: created.id]?.hasLocalPassword == true)
    }

    struct PasswordCase: Sendable {
        let password: String
        let error: String?
        let isSubmitEnabled: Bool
    }

    struct CreateCase: Sendable {
        let email: String
        let password: String
        let emailError: String?
        let passwordError: String?
        let isSubmitEnabled: Bool
    }

    @Test(
        "Create needs a well shaped email and a six character password, with inline errors once typed",
        arguments: [
            CreateCase(
                email: "x@y.z",
                password: TestAccount.totpCode,
                emailError: nil,
                passwordError: nil,
                isSubmitEnabled: true
            ),
            CreateCase(
                email: "x@y.z",
                password: TestValue.shortCode,
                emailError: nil,
                passwordError: L10n.UserManagement.errorPasswordTooShort(6),
                isSubmitEnabled: false
            ),
            CreateCase(
                email: "not-an-email",
                password: "longenough",
                emailError: L10n.UserManagement.errorEmailInvalid,
                passwordError: nil,
                isSubmitEnabled: false
            ),
            CreateCase(email: "", password: "longenough", emailError: nil, passwordError: nil, isSubmitEnabled: false),
            CreateCase(email: "x@y.z", password: "", emailError: nil, passwordError: nil, isSubmitEnabled: false),
        ]
    )
    func createValidation(_ testCase: CreateCase) {
        let sheet = UserManagementFeature.CreateUserState(email: testCase.email, password: testCase.password)

        #expect(sheet.emailError == testCase.emailError)
        #expect(sheet.passwordError == testCase.passwordError)
        #expect(sheet.isSubmitEnabled == testCase.isSubmitEnabled)
    }

    @Test
    func aCreateWhileSubmittingIsNotEnabled() {
        let sheet = UserManagementFeature.CreateUserState(
            email: "x@y.z",
            password: TestAccount.totpCode,
            phase: .loading
        )

        #expect(!sheet.isSubmitEnabled)
    }

    @Test
    func submittingAnInvalidCreateFormDoesNothing() async {
        var state = loadedState([])
        state.createSheet = .init(email: "not-an-email", password: "longenough")
        let store = makeStore(state)

        await store.send(.createSubmitButtonTapped)
        #expect(calls.value.isEmpty)
    }

    @Test
    func aCreateUserFailureKeepsTheSheetOpenWithItsMessage() async {
        var state = loadedState([])
        state.createSheet = .init(email: TestUser.dupeEmail, password: "longenough")
        let store = makeStore(state, createUser: {
            throw FilesClientError.serverMessage(statusCode: 409, message: TestFailure.emailInUse)
        })

        await store.send(.createSubmitButtonTapped) { $0.createSheet?.phase = .loading }
        await store.receive(\.createResponse.failure) {
            $0.createSheet?.phase = .failed(TestFailure.emailInUse)
        }
        #expect(store.state.users.isEmpty)
    }

    @Test
    func settingAPasswordSendsItToastsAndReloadsTheList() async {
        let user = makeUser(id: "2", password: false, oidc: true)
        let refreshed = [makeUser(id: "2", password: true, oidc: true)]
        let store = makeStore(loadedState([user], detail: "2"), users: { refreshed }, setPassword: {})

        await store.send(.detail(.presented(.setPasswordButtonTapped)))
        await store.receive(\.detail.presented.delegate.setPasswordRequested) {
            $0.passwordSheet = .init(userID: "2", userLabel: TestUser.user2Name, hasExistingPassword: false)
        }
        await store
            .send(.binding(.set(\.newPassword, TestAccount.validPassword))) {
                $0.passwordSheet?.password = TestAccount.validPassword
            }
        await store.send(.passwordSubmitButtonTapped) { $0.passwordSheet?.phase = .loading }
        await store.receive(\.passwordResponse.success) {
            $0.passwordSheet = nil
            $0.toast = DSToastNotice(L10n.UserManagement.toastPasswordUpdated, serial: 1)
        }
        await store.receive(\.usersResponse.success) {
            $0.users = IdentifiedArray(uniqueElements: refreshed)
        }
        await store.receive(\.detail.presented.listAnswered) { $0.detail?.user = refreshed[0] }
        #expect(calls.value == [.setPassword(userID: "2", password: TestAccount.validPassword)])
        #expect(store.state.users[id: "2"]?.hasLocalPassword == true)
    }

    @Test
    func aSetPasswordFailureKeepsTheSheetOpenWithItsMessage() async {
        let store = makeStore(loadedState([makeUser(id: "2")], detail: "2"), setPassword: {
            throw FilesClientError.serverMessage(
                statusCode: 400,
                message: "Password must be at least 6 characters long."
            )
        })

        await store.send(.detail(.presented(.setPasswordButtonTapped)))
        await store.receive(\.detail.presented.delegate.setPasswordRequested) {
            $0.passwordSheet = .init(userID: "2", userLabel: TestUser.user2Name, hasExistingPassword: true)
        }
        await store
            .send(.binding(.set(\.newPassword, TestAccount.validPassword))) {
                $0.passwordSheet?.password = TestAccount.validPassword
            }
        await store.send(.passwordSubmitButtonTapped) { $0.passwordSheet?.phase = .loading }
        await store.receive(\.passwordResponse.failure) {
            $0.passwordSheet?.phase = .failed("Password must be at least 6 characters long.")
        }
        #expect(store.state.passwordSheet?.password == TestAccount.validPassword)
    }

    @Test(
        "The password sheet needs six characters",
        arguments: [
            PasswordCase(password: "", error: nil, isSubmitEnabled: false),
            PasswordCase(
                password: TestValue.shortCode, error: L10n.UserManagement.errorPasswordTooShort(6),
                isSubmitEnabled: false
            ),
            PasswordCase(password: TestAccount.totpCode, error: nil, isSubmitEnabled: true),
        ]
    )
    func passwordSheetValidation(_ testCase: PasswordCase) {
        let password = testCase.password
        let error = testCase.error
        let isSubmitEnabled = testCase.isSubmitEnabled
        let sheet = UserManagementFeature.PasswordSheetState(
            userID: "2",
            userLabel: TestUser.user2Name,
            hasExistingPassword: true,
            password: password
        )

        #expect(sheet.passwordError == error)
        #expect(sheet.isSubmitEnabled == isSubmitEnabled)
    }

    @Test
    func submittingAShortPasswordDoesNothing() async {
        var state = loadedState([makeUser(id: "2")], detail: "2")
        state.passwordSheet = .init(
            userID: "2",
            userLabel: TestUser.user2Name,
            hasExistingPassword: true,
            password: TestValue.shortCode
        )
        let store = makeStore(state)

        await store.send(.passwordSubmitButtonTapped)
        #expect(calls.value.isEmpty)
    }

    @Test
    func aNewAccountCannotTakeAUsernameOrAPasswordAccountsEmail() {
        var sheet = UserManagementFeature.CreateUserState(
            takenUsernames: ["user1"],
            passwordEmails: ["user1@example.com"]
        )
        sheet.password = TestAccount.validPassword
        sheet.email = " USER1@example.com "
        sheet.username = "User1"
        #expect(sheet.emailError == L10n.UserManagement.errorEmailTaken)
        #expect(sheet.usernameError == L10n.UserManagement.errorUsernameTaken)
        #expect(!sheet.isSubmitEnabled)
        sheet.email = TestUser.ssoEmail
        sheet.username = "user\u{C9}"
        #expect(sheet.isSubmitEnabled)
    }

    @Test
    func aProfileEditCannotTakeAnotherUsersUsernameOrEmail() {
        var state = loadedState([makeUser(id: "1"), makeUser(id: "2")], detail: "2")
        state.detail?.editUsername = "USER1"
        state.detail?.editEmail = "user1@example.com"
        #expect(state.detail?.profileUsernameError == L10n.UserManagement.errorUsernameTaken)
        #expect(state.detail?.profileEmailError == L10n.UserManagement.errorEmailTaken)
        state.detail?.editUsername = TestUser.user2
        state.detail?.editEmail = TestUser.user2Email
        #expect(state.detail?.profileUsernameError == nil)
        #expect(state.detail?.profileEmailError == nil)
    }
}
