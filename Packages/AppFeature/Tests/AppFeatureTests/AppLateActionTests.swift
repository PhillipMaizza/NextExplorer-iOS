@testable import AppFeature
import AuthFeature
import ComposableArchitecture
import CoreModels
import FilesFeature
import Foundation
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("Actions from a closed destination", .isolatedDependencies)
    struct AppLateActionTests {
        private var lockedState: AppFeature.State {
            let credentials = AppFixtures.credentials(AppFixtures.serverA, TestUser.alice)
            return AppFeature.State(destination: .locked(LockFeature.State(account: AccountSummary(
                credentials,
                isActive: true
            ))))
        }

        @Test("The signed in screens' last action after the lock came up reaches no reducer")
        func authenticatedActionWhileLocked() async {
            let store = TestStore(initialState: lockedState) { AppFeature() }

            await store.send(.destination(.authenticated(.mainTab(.settings(.security(.signInStatusRequested))))))
        }

        @Test("The lock screen's last action after the sign in came up reaches no reducer")
        func lockedActionWhileSignedOut() async {
            let store = TestStore(initialState: AppFeature.State(destination: .loading)) { AppFeature() }

            await store.send(.destination(.locked(.signOutCancelled)))
        }
    }
}
