import ComposableArchitecture
import CoreModels
@testable import FilesServerSettings
@testable import FilesSettings
import FilesSettingsTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsRequireSignInTests: SettingsFeatureTestSupport {
    @Test("Turning require sign in on, changing it and off updates the active account and asks the app to store it")
    func requireSignInChanges() async {
        let state = makeState()
        let accountID = SessionCredentials.accountID(serverURL: serverURL, username: user.username)
        state.$accounts.withLock { [serverURL, user] in
            $0 = [AccountSummary(id: accountID, username: user.username, serverURL: serverURL, isActive: true)]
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
            await store.send(.security(action)) {
                $0.$accounts.withLock { $0[0].requireSignIn = policy }
            }
            await store.receive(\.security.delegate)
            await store.receive(\.delegate, .requireSignInChanged(accountID: accountID, policy))
        }
    }

    @Test("The sign in policy readers follow the active account and fall back to the defaults while it is off")
    func readersFollowTheActiveAccount() {
        let state = makeState()
        #expect(!state.isRequiringSignIn)
        #expect(state.lockAfter == RequireSignIn().lockAfter)
        #expect(state.shouldKeepOfflineFiles == RequireSignIn().shouldKeepOfflineFiles)

        let accountID = SessionCredentials.accountID(serverURL: serverURL, username: user.username)
        state.$accounts.withLock { [serverURL, user] in
            $0 = [AccountSummary(
                id: accountID,
                username: user.username,
                serverURL: serverURL,
                isActive: true,
                requireSignIn: RequireSignIn(lockAfter: .immediately, shouldKeepOfflineFiles: false)
            )]
        }
        #expect(state.isRequiringSignIn)
        #expect(state.lockAfter == .immediately)
        #expect(!state.shouldKeepOfflineFiles)
    }
}
