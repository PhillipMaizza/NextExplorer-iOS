import ComposableArchitecture
import CoreModels
@testable import FilesServerSettings
import FilesSupportTestSupport
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct AccountSecurityLoadingRowsTests {
    @Test(arguments: [(AuthMode.local, true), (.oidc, false)])
    func onlyAPasswordSignInShowsRowsThatStillLoad(authMode: AuthMode, isLoading: Bool) {
        let state = AccountSecurityFeature.State(serverURL: SettingsTestSupport.serverURL, accountID: "account")
        state.$accounts.withLock {
            $0 = [AccountSummary(
                id: state.accountID,
                username: "",
                serverURL: state.serverURL,
                isActive: true,
                authMode: authMode
            )]
        }

        #expect(state.isPasswordRowLoading == isLoading)
        #expect(state.isTwoFactorRowLoading == isLoading)
    }
}
