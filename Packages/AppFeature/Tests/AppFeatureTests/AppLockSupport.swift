@testable import AppFeature
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import Foundation
import Testing
import TestUtils

typealias LockStore = TestStore<AppFeature.State, AppFeature.Action>

enum LockFixture {
    static let leftAt = MockDate.date
    static let longAway = MockDate.date.addingTimeInterval(120)
    static let shortAway = MockDate.date.addingTimeInterval(10)
}

@MainActor
protocol AppLockSuite {
    var recorder: WipeRecorder { get }
    var ended: LockIsolated<[String]> { get }
    var accountList: AsyncGate { get }
}

extension AppLockSuite {
    var policyA: SessionCredentials {
        var credentials = AppFixtures.credentials(AppFixtures.serverA, TestUser.alice)
        credentials.requireSignIn = RequireSignIn(lockAfter: .oneMinute)
        return credentials
    }

    var lockedSummaryA: AccountSummary {
        AccountSummary(policyA.locked, isActive: true)
    }

    func makeStore(
        _ state: AppFeature.State,
        sessions: [SessionCredentials]? = nil,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> LockStore {
        let listed = sessions ?? [policyA.locked]
        return TestStore(initialState: state) {
            AppFeature()
        } withDependencies: { [ended, policyA, accountList] in
            recorder.install(into: &$0)
            recorder.installPendingLog(into: &$0)
            $0.date = .constant(LockFixture.leftAt)
            $0.authClient.lockSessions = { shouldLock in shouldLock(policyA) ? [policyA] : [] }
            $0.authClient.endSession = { credentials in ended.withValue { $0.append(credentials.accountID) } }
            $0.authClient.listSessions = {
                try? await accountList.wait()
                return listed
            }
            $0.authClient.activeAccountID = { AppFixtures.accountA }
            configure(&$0)
        }
    }

    func signedInWithPolicy() -> AppFeature.State {
        let state = AppFeature.State(destination: .authenticated(AuthenticatedFeature.State(
            serverURL: AppFixtures.serverA,
            user: AppFixtures.userA
        )))
        state.$accounts.withLock { $0 = [AccountSummary(policyA, isActive: true)] }
        return state
    }

    func lockedState() -> AppFeature.State {
        let state = AppFeature.State(destination: .locked(LockFeature.State(account: lockedSummaryA)))
        state.$accounts.withLock { [lockedSummaryA] in $0 = [lockedSummaryA] }
        return state
    }
}
