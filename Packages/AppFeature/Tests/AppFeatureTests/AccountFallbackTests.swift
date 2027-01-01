@testable import AppFeature
import AuthClient
import ComposableArchitecture
import CoreModels
@testable import FilesFeature
@testable import FilesServerSettings
@testable import FilesSettings
import Foundation
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("Account fallback", .isolatedDependencies)
    struct AccountFallbackTests {
        private let credentialsA = AppFixtures.credentials(AppFixtures.serverA, TestUser.alice)
        private let credentialsB = AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
        private let recorder = WipeRecorder()

        private func makeStore(
            _ state: AppFeature.State,
            configure: (inout DependencyValues) -> Void = { _ in }
        ) -> TestStore<AppFeature.State, AppFeature.Action> {
            TestStore(initialState: state) {
                AppFeature()
            } withDependencies: {
                recorder.install(into: &$0)
                configure(&$0)
            }
        }

        private func announcedState(dropped: AccountSummary) -> AuthenticatedFeature.State {
            var announced = AuthenticatedFeature.State(serverURL: AppFixtures.serverB, user: AppFixtures.userB)
            announced.mainTab.signedOutAccounts = [dropped]
            return announced
        }

        private func finishHandover(
            _ store: TestStore<AppFeature.State, AppFeature.Action>,
            accountList: AsyncGate,
            confirmation: AsyncGate,
            announced: AuthenticatedFeature.State
        ) async {
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [] }
            }
            confirmation.open()
            await store.receive(\.sessionValidationResponse) {
                $0.returnAccountID = nil
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeB }
                $0.expiredAccounts = []
                $0.destination = AppFixtures.validated(AppFixtures.serverB, AppFixtures.userB)
            }
            await store.receive(\.destination.authenticated.mainTab.userChanged)
            await store.receive(\.destination.authenticated.mainTab.accountsSignedOut) {
                guard case var .authenticated(current) = $0.destination else { return }
                current.mainTab.signedOutAccounts = announced.mainTab.signedOutAccounts
                $0.destination = .authenticated(current)
            }
            await store.receiveSettingsUserApplied(AppFixtures.serverB, AppFixtures.userB, announced: announced)
            await store.receive(\.accountsRefreshed)
            await store.finish()
        }

        @Test("An account stored without a user id gets it from the first answer")
        func validationFillsInTheUserID() async {
            var stored = credentialsA
            stored.userID = nil
            let saved = LockIsolated<[User]>([])
            let store = makeStore(AppFeature.State(
                destination: AppFixtures.confirmed(AppFixtures.serverA, AppFixtures.userA)
            )) {
                $0.authClient.setProfile = { _, user in saved.withValue { $0.append(user) } }
                $0.authClient.listSessions = { [] }
            }

            await store.send(.sessionValidationResponse(.success(AppFixtures.userA), stored)) {
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
            }
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(saved.value == [AppFixtures.userA])
        }

        @Test("Confirming the signed in user keeps what the account already loaded")
        func validationKeepsTheLoadedTree() async {
            var state = AppFeature.State(destination: AppFixtures.confirmed(AppFixtures.serverA, AppFixtures.userA))
            let placeholder = User(id: "", username: AppFixtures.userA.username, email: nil)
            var loaded = AuthenticatedFeature.State(serverURL: AppFixtures.serverA, user: placeholder)
            loaded.mainTab.browse.root.isTrashAvailable = true
            state.destination = .authenticated(loaded)
            let store = makeStore(state) {
                $0.authClient.setProfile = { _, _ in }
                $0.authClient.listSessions = { [] }
            }

            var confirmed = loaded
            confirmed.user = AppFixtures.userA

            await store.send(.sessionValidationResponse(.success(AppFixtures.userA), credentialsA)) {
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
                $0.destination = .authenticated(confirmed)
            }
            await store.receive(\.destination.authenticated.mainTab.userChanged)
            confirmed.mainTab.settings.user = AppFixtures.userA
            await store.receive(\.destination.authenticated.mainTab.settings.userChanged) {
                $0.destination = .authenticated(confirmed)
            }
            confirmed.mainTab.settings.admin.userID = AppFixtures.userA.id
            await store.receive(\.destination.authenticated.mainTab.settings.admin.userChanged) {
                $0.destination = .authenticated(confirmed)
            }
            await store.receive(\.accountsRefreshed)
            await store.finish()
        }

        @Test("An account dropped for an ended session is named once the next account is up")
        func droppedAccountIsAnnouncedOnTheNextAccount() async {
            let state = AppFeature.State(destination: AppFixtures.confirmed(AppFixtures.serverA, AppFixtures.userA))
            state.$accounts.withLock {
                $0 = [AccountSummary(credentialsA, isActive: true), AccountSummary(credentialsB, isActive: false)]
            }
            let credentialsB = credentialsB
            let confirmation = AsyncGate()
            let accountList = AsyncGate()
            let store = makeStore(state) {
                recorder.installPendingLog(into: &$0)
                $0.authClient.listSessions = {
                    try? await accountList.wait()
                    return []
                }
                $0.authClient.removeAccount = { _ in credentialsB }
                $0.authClient.me = { [userB = AppFixtures.userB] _ in
                    try await confirmation.wait()
                    return userB
                }
            }

            let dropped = AccountSummary(credentialsA, isActive: true)
            let announced = announcedState(dropped: dropped)

            await store.send(.sessionValidationResponse(.failure(.sessionExpired), credentialsA))
            await store.receive(\.activeAccountTornDown) {
                $0.expiredAccounts = [dropped]
            }
            await store.receive(\.activateAccount) {
                $0.returnAccountID = AppFixtures.accountA
                $0.destination = AppFixtures.optimistic(AppFixtures.serverB, username: TestUser.bob)
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            await finishHandover(store, accountList: accountList, confirmation: confirmation, announced: announced)
        }

        @Test("A switch to an account whose session ended goes back to the account it came from")
        func failedSwitchReturnsToThePreviousAccount() async {
            let credentialsC = AppFixtures.credentials(AppFixtures.serverA, TestUser.jane)
            var state = AppFeature.State(destination: AppFixtures.confirmed(AppFixtures.serverA, AppFixtures.userA))
            state.returnAccountID = credentialsB.accountID
            state.$accounts.withLock {
                $0 = [
                    AccountSummary(credentialsC, isActive: false),
                    AccountSummary(credentialsA, isActive: true),
                    AccountSummary(credentialsB, isActive: false),
                ]
            }
            let credentialsB = credentialsB
            let confirmation = AsyncGate()
            let accountList = AsyncGate()
            let store = makeStore(state) {
                recorder.installPendingLog(into: &$0)
                $0.authClient.listSessions = {
                    try? await accountList.wait()
                    return []
                }
                $0.authClient.removeAccount = { _ in credentialsC }
                $0.authClient.switchAccount = { $0 == credentialsB.accountID ? credentialsB : nil }
                $0.authClient.me = { [userB = AppFixtures.userB] _ in
                    try await confirmation.wait()
                    return userB
                }
            }
            let dropped = AccountSummary(credentialsA, isActive: true)
            let announced = announcedState(dropped: dropped)

            await store.send(.sessionValidationResponse(.failure(.sessionExpired), credentialsA))
            await store.receive(\.activeAccountTornDown) {
                $0.expiredAccounts = [dropped]
            }
            await store.receive(\.activateAccount) {
                $0.destination = AppFixtures.optimistic(AppFixtures.serverB, username: TestUser.bob)
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            await finishHandover(store, accountList: accountList, confirmation: confirmation, announced: announced)
        }

        struct ProfileCase: Sendable, CustomTestStringConvertible {
            let name: String
            let displayName: String?
            let roles: [String]
            let expectedSave: String?

            var testDescription: String {
                name
            }
        }

        @Test(
            "A session check keeps the account's stored name and role in step with the server",
            arguments: [
                ProfileCase(
                    name: "renamed and promoted",
                    displayName: "Alice Example",
                    roles: [UserRole.admin],
                    expectedSave: "Alice Example true"
                ),
                ProfileCase(
                    name: "promoted only",
                    displayName: nil,
                    roles: [UserRole.admin],
                    expectedSave: " true"
                ),
                ProfileCase(
                    name: "unchanged",
                    displayName: nil,
                    roles: [],
                    expectedSave: nil
                ),
            ]
        )
        func validationKeepsTheStoredProfileInStep(_ profileCase: ProfileCase) async {
            let renamed = User(
                id: AppFixtures.userA.id,
                username: TestUser.alice,
                email: nil,
                displayName: profileCase.displayName,
                roles: profileCase.roles
            )
            let calls = LockIsolated<[String]>([])
            let store = makeStore(AppFeature.State(destination: .authenticated(AuthenticatedFeature.State(
                serverURL: AppFixtures.serverA,
                user: AppFixtures.userA
            )))) {
                $0.authClient.setProfile = { id, user in
                    calls.withValue { $0.append("\(id) \(user.displayName ?? "") \(user.isAdmin)") }
                }
                $0.authClient.listSessions = {
                    calls.withValue { $0.append("list") }
                    return []
                }
            }

            await store.send(.sessionValidationResponse(.success(renamed), credentialsA)) {
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
                $0.destination = AppFixtures.validated(AppFixtures.serverA, renamed, replacing: AppFixtures.userA)
            }
            if renamed != AppFixtures.userA {
                await store.receiveSettingsUser(AppFixtures.serverA, renamed)
            }
            await store.receive(\.accountsRefreshed)
            await store.finish()

            let saves = profileCase.expectedSave.map { ["\(AppFixtures.accountA) \($0)"] } ?? []
            #expect(calls.value == saves + ["list"])
        }
    }
}
