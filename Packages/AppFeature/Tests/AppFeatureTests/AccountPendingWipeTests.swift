@testable import AppFeature
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import FilesSettings
import Foundation
import NetworkClient
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("Account boundary pending wipes", .isolatedDependencies)
    struct AccountPendingWipeTests: AccountBoundarySuite {
        let recorder = WipeRecorder()

        private func writeStaleListing(_ directory: DirectoryCacheStore, _ account: String, _ serverURL: URL) {
            directory.bound(to: account).write(
                serverURL: serverURL,
                path: TestFolder.docs,
                result: AppFixtures.readOnlyListing(),
                etag: nil,
                fetchedAt: MockDate.date
            )
        }

        private func staleEntry(_ account: String, _ serverURL: URL) -> (PendingAccountWipes, DirectoryCacheStore) {
            let pending = PendingAccountWipes.inMemory()
            pending.add(account)
            let directory = DirectoryCacheStore.inMemory()
            writeStaleListing(directory, account, serverURL)
            return (pending, directory)
        }

        private func installReturningAccountA(
            _ deps: inout DependencyValues,
            confirmation: AsyncGate,
            accountList: AsyncGate
        ) {
            deps.authClient.me = { _ in
                try await confirmation.wait()
                return AppFixtures.userA
            }
            deps.authClient.listSessions = { [credentialsA] in
                try? await accountList.wait()
                return [credentialsA]
            }
            deps.authClient.listSessionsOrThrow = { [] }
            deps.authClient.activeAccountID = { AppFixtures.accountA }
        }

        private func installFallThrough(
            _ deps: inout DependencyValues,
            secondPass: AsyncGate,
            confirmation: AsyncGate,
            accountList: AsyncGate
        ) {
            deps.authClient.me = { [userB = AppFixtures.userB] url in
                if url == AppFixtures.serverA {
                    throw AuthClientError.sessionExpired
                }
                try await confirmation.wait()
                return userB
            }
            deps.authClient.removeAccount = { [recorder, credentialsB] id in
                recorder.record(.accountRemoved(id))
                return credentialsB
            }
            deps.authClient.listSessions = { [credentialsB] in
                try? await accountList.wait()
                return [credentialsB]
            }
            deps.authClient.listSessionsOrThrow = { [credentialsB] in
                try await secondPass.wait()
                return [credentialsB]
            }
            deps.authClient.activeAccountID = { AppFixtures.accountB }
        }

        private func expectSecondPassWiped(pending: PendingAccountWipes, directory: DirectoryCacheStore) {
            #expect(pending.accounts().isEmpty, "the second pass never ran for \(pending.accounts())")
            #expect(
                directory.bound(to: AppFixtures.accountA)
                    .read(serverURL: AppFixtures.serverA, path: TestFolder.docs) == nil,
                "an entry written after the first wipe is removed by the second pass"
            )
            let accountWipeWithoutDirectory: [WipeRecorder.Event] = [
                .thumbnailMemoryCleared,
                .jsonAccountCleared(AppFixtures.accountA),
                .previewAccountCleared(AppFixtures.accountA),
                .uploadThumbnailsAccountCleared(AppFixtures.accountA),
                .offlineAccountCleared(AppFixtures.accountA),
            ]
            #expect(
                recorder.events
                    .value == [.accountRemoved(AppFixtures.accountA)] + accountWipeWithoutDirectory +
                    [.thumbnailMemoryCleared]
                    + accountWipeWithoutDirectory,
                "wiped once on expiry and once more by the second pass"
            )
        }

        @Test(
            "An expiry that falls through to another account finishes its second pass, wipes what a late writer left and drains the list"
        )
        func fallThroughDrainsThePendingList() async {
            let pending = PendingAccountWipes.inMemory()
            let directory = DirectoryCacheStore.inMemory()
            let secondPass = AsyncGate()
            let confirmation = AsyncGate()
            let accountList = AsyncGate()
            let store = makeStore(activeState(AppFixtures.serverA, AppFixtures.userA)) {
                $0.pendingAccountWipes = pending
                $0.directoryCacheStore = directory
                installFallThrough(&$0, secondPass: secondPass, confirmation: confirmation, accountList: accountList)
            }

            await store.send(.sessionExpiryDetected)
            await store.receive(\.sessionExpiryConfirmed)
            await store.receive(\.activeAccountTornDown)
            await store.receive(\.activateAccount) {
                $0.returnAccountID = AppFixtures.accountA
                $0.destination = AppFixtures.optimistic(AppFixtures.serverB, username: TestUser.bob)
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [AppFixtures.summaryB] }
            }

            writeStaleListing(directory, AppFixtures.accountA, AppFixtures.serverA)
            secondPass.open()
            confirmation.open()
            await store.receive(\.sessionValidationResponse) {
                $0.returnAccountID = nil
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeB }
                $0.destination = AppFixtures.validated(AppFixtures.serverB, AppFixtures.userB)
            }
            await store.receiveSettingsUser(AppFixtures.serverB, AppFixtures.userB)
            await store.receive(\.accountsRefreshed)
            await store.finish()

            expectSecondPassWiped(pending: pending, directory: directory)
        }

        @Test("Activating an account unlists its stale pending entry and drops the last one's preferences")
        func activatingAnAccountDropsItsStalePendingEntry() async {
            let (pending, directory) = staleEntry(AppFixtures.accountA, AppFixtures.serverA)
            let confirmation = AsyncGate()
            let accountList = AsyncGate()
            let leaving = activeState(AppFixtures.serverB, AppFixtures.userB)
            leaving.$preferences.withLock { $0.shouldShowHiddenFiles = true }
            let store = makeStore(leaving) {
                $0.pendingAccountWipes = pending
                $0.directoryCacheStore = directory
                installReturningAccountA(&$0, confirmation: confirmation, accountList: accountList)
            }

            await store.send(.activateAccount(credentialsA)) {
                $0.returnAccountID = AppFixtures.accountB
                $0.$preferences.withLock { $0 = UserPreferences() }
                $0.destination = AppFixtures.optimistic(AppFixtures.serverA, username: TestUser.alice)
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountB)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [AppFixtures.summaryA] }
            }
            confirmation.open()
            await store.receive(\.sessionValidationResponse) {
                $0.returnAccountID = nil
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
                $0.destination = AppFixtures.validated(AppFixtures.serverA, AppFixtures.userA)
            }
            await store.receiveSettingsUser(AppFixtures.serverA, AppFixtures.userA)
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(pending.accounts().isEmpty)
            #expect(directory.bound(to: AppFixtures.accountA)
                .read(serverURL: AppFixtures.serverA, path: TestFolder.docs) != nil)
            #expect(
                recorder.events.value == [.thumbnailMemoryCleared],
                "the account was signed back in, so only the decoded thumbnails shared by every account go"
            )
        }

        @Test("Restoring a session at launch unlists a stale pending entry for it, so it is never wiped")
        func restoringAnAccountDropsItsStalePendingEntry() async {
            let (pending, directory) = staleEntry(AppFixtures.accountA, AppFixtures.serverA)
            let confirmation = AsyncGate()
            let accountList = AsyncGate()
            let store = makeStore(AppFeature.State()) {
                $0.pendingAccountWipes = pending
                $0.directoryCacheStore = directory
                installReturningAccountA(&$0, confirmation: confirmation, accountList: accountList)
            }

            await store.send(.sessionRestoreResponse(credentialsA)) {
                $0.destination = AppFixtures.optimistic(AppFixtures.serverA, username: TestUser.alice)
            }
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [AppFixtures.summaryA] }
            }
            confirmation.open()
            await store.receive(\.sessionValidationResponse) {
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
                $0.destination = AppFixtures.validated(AppFixtures.serverA, AppFixtures.userA)
            }
            await store.receiveSettingsUser(AppFixtures.serverA, AppFixtures.userA)
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(pending.accounts().isEmpty)
            #expect(directory.bound(to: AppFixtures.accountA)
                .read(serverURL: AppFixtures.serverA, path: TestFolder.docs) != nil)
            #expect(recorder.events.value.isEmpty, "the account has a session again, so nothing is wiped")
        }

        @Test("Signing in again at the login screen unlists a stale pending entry for the account")
        func signingInAgainDropsTheStalePendingEntry() async {
            let pending = PendingAccountWipes.inMemory()
            pending.add(AppFixtures.accountA)
            let store = makeStore(AppFeature.State(destination: .unauthenticated(.init()))) {
                $0.pendingAccountWipes = pending
            }

            await store.send(.destination(.unauthenticated(.delegate(.authenticated(
                AppFixtures.userA,
                AppFixtures.serverA
            ))))) {
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
                $0.didAuthenticateFromLogin = true
                $0.destination = AppFixtures.confirmed(AppFixtures.serverA, AppFixtures.userA)
            }
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(pending.accounts().isEmpty)
        }

        @Test("Adding an account unlists a stale pending entry for it and finishes the other wipes")
        func addingAnAccountDropsItsStalePendingEntry() async {
            let (pending, directory) = staleEntry(AppFixtures.accountB, AppFixtures.serverB)
            var state = activeState(AppFixtures.serverA, AppFixtures.userA)
            state.pendingAddedAccount = AppFeature.AddedAccount(user: AppFixtures.userB, serverURL: AppFixtures.serverB)
            let accountList = AsyncGate()
            let store = makeStore(state) {
                $0.pendingAccountWipes = pending
                $0.directoryCacheStore = directory
                $0.authClient.listSessions = { [credentialsB] in
                    try? await accountList.wait()
                    return [credentialsB]
                }
                $0.authClient.listSessionsOrThrow = { [] }
                $0.authClient.switchAccount = { [credentialsB] _ in credentialsB }
                $0.authClient.activeAccountID = { AppFixtures.accountB }
            }

            await store.send(.addAccountSheetDismissed)
            await store.receive(\.addedAccountOpened) {
                $0.pendingAddedAccount = nil
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeB }
                $0.destination = AppFixtures.confirmed(AppFixtures.serverB, AppFixtures.userB)
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [AppFixtures.summaryB] }
            }
            await store.finish()

            #expect(pending.accounts().isEmpty)
            #expect(directory.bound(to: AppFixtures.accountB)
                .read(serverURL: AppFixtures.serverB, path: TestFolder.docs) != nil)
            #expect(
                recorder.events.value == [.thumbnailMemoryCleared] + WipeRecorder.prune(
                    origins: [AppFixtures.originB],
                    accounts: []
                ),
                "the account that was added is not wiped, and the stored list is empty here on purpose so the pending entry can only be saved by unlisting"
            )
        }
    }
}
