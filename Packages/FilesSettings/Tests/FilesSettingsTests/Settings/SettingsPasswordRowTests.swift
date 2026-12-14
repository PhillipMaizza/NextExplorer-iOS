import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
@testable import FilesSettings
import FilesSettingsTestSupport
import Foundation
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsPasswordRowTests: SettingsFeatureTestSupport {
    struct MethodsCase: Sendable {
        let result: Result<[SignInMethod], FilesClientError>
        let expected: AccountSecurityFeature.PasswordStatus
    }

    @Test(arguments: [
        MethodsCase(
            result: .success([SignInMethod(id: "m1", type: "local_password", provider: "Password")]),
            expected: .present
        ),
        MethodsCase(result: .success([SignInMethod(id: "m2", type: "oidc", provider: "PocketID")]), expected: .absent),
        MethodsCase(result: .success([]), expected: .absent),
        MethodsCase(result: .failure(.server(statusCode: 500)), expected: .unconfirmed),
    ])
    func theSignInMethodsDecideWhetherTheAccountHasAPassword(_ testCase: MethodsCase) async {
        let store = makeStore()

        await store
            .send(.security(.authMethodsResponse(testCase.result))) { $0.security.passwordStatus = testCase.expected }
    }

    struct StatusCase: Sendable {
        let result: Result<AuthStatus, FilesClientError>
        let expected: AccountSecurityFeature.LocalSignInStatus
    }

    @Test(arguments: [
        StatusCase(result: .success(AuthStatus(localEnabled: true, oidcEnabled: false)), expected: .enabled),
        StatusCase(result: .success(AuthStatus(localEnabled: false, oidcEnabled: true)), expected: .disabled),
        StatusCase(result: .failure(.server(statusCode: 500)), expected: .unconfirmed),
    ])
    func theServerStatusDecidesWhetherPasswordSignInIsOn(_ testCase: StatusCase) async {
        let store = makeStore()

        await store
            .send(.security(.authStatusResponse(testCase.result))) { $0.security.localSignInStatus = testCase.expected }
    }

    struct RowsCase: Sendable {
        let signIn: AccountSecurityFeature.LocalSignInStatus
        let password: AccountSecurityFeature.PasswordStatus
        let showsPassword: Bool
        let showsTwoFactor: Bool
    }

    @Test(arguments: [
        RowsCase(signIn: .unknown, password: .unknown, showsPassword: false, showsTwoFactor: false),
        RowsCase(signIn: .unknown, password: .present, showsPassword: false, showsTwoFactor: false),
        RowsCase(signIn: .enabled, password: .unknown, showsPassword: true, showsTwoFactor: false),
        RowsCase(signIn: .unconfirmed, password: .unconfirmed, showsPassword: true, showsTwoFactor: true),
        RowsCase(signIn: .unconfirmed, password: .absent, showsPassword: true, showsTwoFactor: false),
        RowsCase(signIn: .enabled, password: .present, showsPassword: true, showsTwoFactor: true),
        RowsCase(signIn: .enabled, password: .absent, showsPassword: true, showsTwoFactor: false),
        RowsCase(signIn: .disabled, password: .present, showsPassword: false, showsTwoFactor: false),
        RowsCase(signIn: .disabled, password: .absent, showsPassword: false, showsTwoFactor: false),
    ])
    func thePasswordAndTwoFactorRowsFollowTheServerAndTheAccount(_ testCase: RowsCase) {
        var state = makeState()
        state.security.localSignInStatus = testCase.signIn
        state.security.passwordStatus = testCase.password

        #expect(state.security.shouldShowPasswordRow == testCase.showsPassword)
        #expect(state.security.shouldShowTwoFactorRow == testCase.showsTwoFactor)
    }

    @Test("A failed refetch keeps the answer the server already gave")
    func aFailedRefetchKeepsTheKnownStatus() async {
        var state = makeState()
        state.security.passwordStatus = .absent
        state.security.localSignInStatus = .disabled
        let store = makeStore(state: state)

        await store.send(.security(.authMethodsResponse(.failure(.server(statusCode: 500)))))
        await store.send(.security(.authStatusResponse(.failure(.server(statusCode: 500)))))
    }

    @Test("A menu shown before Settings asks for the sign in rows, until both answers are in")
    func theAccountMenuAsksForTheStatus() async {
        let statusGate = AsyncGate()
        let store = TestStore(initialState: makeState()) { SettingsFeature() } withDependencies: {
            $0.filesClient.fetchAuthMethods = { _ in [] }
            $0.filesClient.fetchAuthStatus = { _ in
                try await statusGate.wait()
                return AuthStatus(localEnabled: true, oidcEnabled: false)
            }
        }

        await store.send(.security(.signInStatusRequested))
        await store.receive(\.security.authMethodsResponse) { $0.security.passwordStatus = .absent }
        statusGate.open()
        await store.receive(\.security.authStatusResponse) { $0.security.localSignInStatus = .enabled }
        await store.send(.security(.signInStatusRequested))
    }

    @Test(arguments: [
        (AccountSecurityFeature.PasswordStatus.present, ChangePasswordFeature.Mode.change),
        (.absent, .add),
        (.unknown, .change),
    ])
    func theChangePasswordScreenOpensInTheModeTheAccountNeeds(
        status: AccountSecurityFeature.PasswordStatus,
        mode: ChangePasswordFeature.Mode
    ) async {
        var state = makeState()
        state.security.passwordStatus = status
        let store = makeStore(state: state)

        await store.send(.security(.changePasswordButtonTapped)) {
            $0.security.changePassword = ChangePasswordFeature.State(serverURL: serverURL, mode: mode)
        }
    }

    @Test(arguments: [
        (AccountSecurityFeature.PasswordStatus.present, true),
        (.absent, false),
        (.unknown, true),
    ])
    func aSingleSignOnAccountIsNotAskedForAPasswordToMakeAToken(
        status: AccountSecurityFeature.PasswordStatus,
        isPasswordRequired: Bool
    ) async {
        var state = makeState()
        state.security.passwordStatus = status
        let store = makeStore(state: state)

        await store.send(.security(.apiTokensButtonTapped)) {
            $0.security.apiTokens = APITokensFeature.State(serverURL: serverURL, isPasswordRequired: isPasswordRequired)
        }
    }

    @Test
    func addingAPasswordClosesTheScreenAndTurnsTheRowIntoChangePassword() async {
        var state = makeState()
        state.security.passwordStatus = .absent
        state.security.changePassword = ChangePasswordFeature.State(serverURL: serverURL, mode: .add)
        let store = makeStore(state: state)

        await store.send(.security(.changePassword(.presented(.delegate(.passwordAdded))))) {
            $0.security.passwordStatus = .present
            $0.security.changePassword = nil
        }
    }
}
