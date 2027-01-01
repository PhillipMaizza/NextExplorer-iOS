import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct AccountSecurityFeatureTests {
    private let serverURL = SettingsTestSupport.serverURL
    private let summary = ClientCertificateSummary(subject: TestCertificate.subject)

    private func makeState(
        serverURL: URL? = nil,
        password: AccountSecurityFeature.PasswordStatus = .unknown,
        signIn: AccountSecurityFeature.LocalSignInStatus = .unknown,
        certificate: ClientCertificateFeature.Status = .empty
    ) -> AccountSecurityFeature.State {
        AccountSecurityFeature.State(
            serverURL: serverURL ?? self.serverURL,
            accountID: "account",
            passwordStatus: password,
            localSignInStatus: signIn,
            clientCertificateStatus: certificate
        )
    }

    private func makeStore(
        state: AccountSecurityFeature.State? = nil,
        configure: @escaping (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<AccountSecurityFeature> {
        TestStore(initialState: state ?? makeState()) {
            AccountSecurityFeature()
        } withDependencies: {
            configure(&$0)
        }
    }

    @Test
    func appearingLooksTheCertificateUpForThisServersHostAndPort() async throws {
        let asked = LockIsolated<[ClientCertificateOrigin]>([])
        let origin = try #require(ClientCertificateOrigin(url: serverURL))
        let store = makeStore {
            $0.clientCertificateClient.summary = { [summary] origin in
                asked.withValue { $0.append(origin) }
                return summary
            }
        }

        await store.send(.appeared)
        await store.receive(\.clientCertificateStatusLoaded) { $0.clientCertificateStatus = .installed(summary) }

        #expect(asked.value == [origin])
    }

    @Test
    func appearingOnAServerWithoutAHostLooksNothingUp() async {
        let store = makeStore(state: makeState(serverURL: URL(fileURLWithPath: "/tmp")))

        await store.send(.appeared)
    }

    @Test
    func theLookupAnswerFillsTheRow() async {
        let store = makeStore()

        await store.send(.clientCertificateStatusLoaded(summary)) { $0.clientCertificateStatus = .installed(summary) }
        await store.send(.clientCertificateStatusLoaded(nil)) { $0.clientCertificateStatus = .empty }
    }

    @Test
    func reloadingTheStatusAsksEvenWhenItIsSettled() async {
        let statusGate = AsyncGate()
        let store = makeStore(state: makeState(password: .present, signIn: .enabled)) {
            $0.filesClient.fetchAuthMethods = { _ in [] }
            $0.filesClient.fetchAuthStatus = { _ in
                try await statusGate.wait()
                return AuthStatus(localEnabled: false, oidcEnabled: true)
            }
        }

        await store.send(.statusReloadRequested)
        await store.receive(\.authMethodsResponse.success) { $0.passwordStatus = .absent }
        statusGate.open()
        await store.receive(\.authStatusResponse.success) { $0.localSignInStatus = .disabled }
    }

    @Test
    func aSettledStatusIsNotAskedForByTheMenu() async {
        let store = makeStore(state: makeState(password: .present, signIn: .enabled))

        await store.send(.signInStatusRequested)
    }

    @Test
    func anUnsettledStatusIsAskedForByTheMenuAndFilledIn() async {
        let statusGate = AsyncGate()
        let store = makeStore {
            $0.filesClient.fetchAuthMethods = { _ in [SignInMethod(
                id: "m1",
                type: "local_password",
                provider: "Password"
            )] }
            $0.filesClient.fetchAuthStatus = { _ in
                try await statusGate.wait()
                return AuthStatus(localEnabled: true, oidcEnabled: false)
            }
        }

        await store.send(.signInStatusRequested)
        await store.receive(\.authMethodsResponse.success) { $0.passwordStatus = .present }
        statusGate.open()
        await store.receive(\.authStatusResponse.success) { $0.localSignInStatus = .enabled }
        await store.send(.signInStatusRequested)
    }

    @Test
    func failedAnswersMarkUnknownStatusesUnconfirmedAndKeepKnownOnes() async {
        let unknown = makeStore()
        await unknown.send(.authMethodsResponse(.failure(.offline))) { $0.passwordStatus = .unconfirmed }
        await unknown.send(.authStatusResponse(.failure(.offline))) { $0.localSignInStatus = .unconfirmed }

        let known = makeStore(state: makeState(password: .absent, signIn: .disabled))
        await known.send(.authMethodsResponse(.failure(.offline)))
        await known.send(.authStatusResponse(.failure(.offline)))
    }

    @Test(arguments: [
        (
            [SignInMethod(id: "m1", type: "local_password", provider: "Password")],
            AccountSecurityFeature.PasswordStatus.present
        ),
        ([SignInMethod(id: "m2", type: "oidc", provider: "PocketID")], .absent),
        ([], .absent),
    ])
    func theSignInMethodsDecideWhetherTheAccountHasAPassword(
        methods: [SignInMethod],
        expected: AccountSecurityFeature.PasswordStatus
    ) async {
        let store = makeStore()

        await store.send(.authMethodsResponse(.success(methods))) { $0.passwordStatus = expected }
    }

    @Test(arguments: [(true, AccountSecurityFeature.LocalSignInStatus.enabled), (false, .disabled)])
    func theServerStatusDecidesWhetherPasswordSignInIsOn(
        isLocalEnabled: Bool,
        expected: AccountSecurityFeature.LocalSignInStatus
    ) async {
        let store = makeStore()

        await store.send(.authStatusResponse(.success(AuthStatus(localEnabled: isLocalEnabled, oidcEnabled: false)))) {
            $0.localSignInStatus = expected
        }
    }

    @Test(arguments: [
        (AccountSecurityFeature.PasswordStatus.present, ChangePasswordFeature.Mode.change),
        (.absent, .add),
        (.unknown, .change),
    ])
    func changePasswordOpensInTheModeTheAccountNeeds(
        status: AccountSecurityFeature.PasswordStatus,
        mode: ChangePasswordFeature.Mode
    ) async {
        let store = makeStore(state: makeState(password: status))

        await store.send(.changePasswordButtonTapped) {
            $0.changePassword = ChangePasswordFeature.State(serverURL: serverURL, mode: mode)
        }
        await store.send(.changePassword(.dismiss)) { $0.changePassword = nil }
    }

    @Test
    func addingAPasswordClosesTheScreenAndTurnsTheRowIntoChangePassword() async {
        var state = makeState(password: .absent)
        state.changePassword = ChangePasswordFeature.State(serverURL: serverURL, mode: .add)
        let store = makeStore(state: state)

        await store.send(.changePassword(.presented(.delegate(.passwordAdded)))) {
            $0.passwordStatus = .present
            $0.changePassword = nil
        }
    }

    @Test
    func aChangedPasswordGoesBackWithAMessageOnThePhoneOnly() async {
        var state = makeState(password: .present)
        state.changePassword = ChangePasswordFeature.State(serverURL: serverURL, mode: .change)
        let store = makeStore(state: state)

        guard Device.isPhone else {
            await store.send(.changePassword(.presented(.delegate(.passwordChanged))))
            return
        }
        await store.send(.changePassword(.presented(.delegate(.passwordChanged)))) {
            $0.changePassword = nil
            $0.passwordToast = DSToastNotice(L10n.UserManagement.toastPasswordUpdated, after: nil)
        }
        await store.send(.passwordToastDismissed) { $0.passwordToast = nil }
    }

    @Test
    func onlyAnInstalledCertificateHasANameForItsRow() {
        #expect(makeState(certificate: .installed(summary)).clientCertificateName == summary.subject)
        #expect(makeState(certificate: .empty).clientCertificateName == nil)
    }

    @Test
    func twoFactorOpensAndCloses() async {
        let store = makeStore()

        await store.send(.twoFactorButtonTapped) {
            $0.twoFactor = TwoFactorFeature.State(serverURL: serverURL)
        }
        await store.send(.twoFactor(.dismiss)) { $0.twoFactor = nil }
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
        let store = makeStore(state: makeState(password: status))

        await store.send(.apiTokensButtonTapped) {
            $0.apiTokens = APITokensFeature.State(serverURL: serverURL, isPasswordRequired: isPasswordRequired)
        }
        await store.send(.apiTokens(.dismiss)) { $0.apiTokens = nil }
    }

    @Test
    func theTwoFactorScreenHandlesItsOwnActions() async {
        let store = makeStore()
        await store.send(.twoFactorButtonTapped) { $0.twoFactor = TwoFactorFeature.State(serverURL: serverURL) }

        await store.send(.twoFactor(.presented(.codeChanged("12")))) { $0.twoFactor?.code = "12" }
    }

    @Test
    func theAPITokensScreenHandlesItsOwnActions() async {
        var state = makeState()
        state.apiTokens = APITokensFeature.State(serverURL: serverURL, phase: .loaded)
        let store = makeStore(state: state)

        await store.send(.apiTokens(.presented(.newTokenButtonTapped))) {
            $0.apiTokens?.createForm = APITokensFeature.CreateForm()
        }
    }

    @Test
    func requireSignInUpdatesTheActiveAccountAndAsksTheAppToStoreIt() async {
        let state = makeState()
        state.$accounts.withLock {
            $0 = [AccountSummary(
                id: "account",
                username: TestUser.jane,
                serverURL: SettingsTestSupport.serverURL,
                isActive: true
            )]
        }
        let store = makeStore(state: state)
        let quick = RequireSignIn(lockAfter: .immediately, shouldKeepOfflineFiles: false)

        let steps: [(AccountSecurityFeature.Action, RequireSignIn?)] = [
            (.requireSignInToggled(true), RequireSignIn()),
            (.lockAfterChanged(.immediately), RequireSignIn(lockAfter: .immediately)),
            (.shouldKeepOfflineFilesChanged(false), quick),
            (.requireSignInToggled(false), nil),
        ]
        for (action, policy) in steps {
            await store.send(action) {
                $0.$accounts.withLock { $0[0].requireSignIn = policy }
            }
            await store.receive(\.delegate, .requireSignInChanged(accountID: "account", policy))
        }
    }

    @Test
    func changingTheLockOrOfflineKeepWhileRequireSignInIsOffDoesNothing() async {
        let store = makeStore()

        await store.send(.lockAfterChanged(.immediately))
        await store.send(.shouldKeepOfflineFilesChanged(false))
    }

    @Test
    func requireSignInForAnAccountNotInTheListStillReportsUp() async {
        let store = makeStore()

        await store.send(.requireSignInToggled(false))
        await store.receive(\.delegate, .requireSignInChanged(accountID: "account", nil))
    }

    @Test
    func tappingTheCertificateRowSeedsTheSheetWithTheInstalledOne() async throws {
        let origin = try #require(ClientCertificateOrigin(url: serverURL))
        let store = makeStore(state: makeState(certificate: .installed(summary)))

        await store.send(.clientCertificateButtonTapped) {
            $0.clientCertificate = ClientCertificateFeature.State(origin: origin, status: .installed(summary))
        }
        await store.send(.clientCertificate(.dismiss)) { $0.clientCertificate = nil }
    }

    @Test
    func tappingTheCertificateRowOnAServerWithoutAHostDoesNothing() async {
        let store = makeStore(state: makeState(serverURL: URL(fileURLWithPath: "/tmp")))

        await store.send(.clientCertificateButtonTapped)
    }

    @Test
    func installingAndRemovingInTheSheetKeepTheRowInStep() async throws {
        let origin = try #require(ClientCertificateOrigin(url: serverURL))
        var state = makeState()
        state.clientCertificate = ClientCertificateFeature.State(origin: origin, status: .empty)
        let store = makeStore(state: state)

        await store.send(.clientCertificate(.presented(.delegate(.installed(summary))))) {
            $0.clientCertificateStatus = .installed(summary)
        }
        await store.send(.clientCertificate(.presented(.delegate(.removed)))) {
            $0.clientCertificateStatus = .empty
        }
    }
}
