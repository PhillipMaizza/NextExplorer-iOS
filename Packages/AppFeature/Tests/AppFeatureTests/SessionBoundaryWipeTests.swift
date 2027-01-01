@testable import AppFeature
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import FilesSettings
import FilesTransfers
import Foundation
import NetworkClient
import Testing
import TestUtils

extension AppSuites {
    /// Rule #11 end to end: every store that can hold one account's data is wiped at every
    /// session boundary. Runs on iOS and macOS, so the Mac sign in path is covered by the same
    /// assertions as the phone's.
    @MainActor
    @Suite("Session boundary wipe", .isolatedDependencies)
    struct SessionBoundaryWipeTests {
        private typealias Store = TestStore<AppFeature.State, AppFeature.Action>

        private let recorder = WipeRecorder()

        private func makeStore(
            _ state: AppFeature.State,
            configure: (inout DependencyValues) -> Void = { _ in }
        ) -> Store {
            TestStore(initialState: state) {
                AppFeature()
            } withDependencies: {
                recorder.install(into: &$0)
                configure(&$0)
            }
        }

        private func signedIn(_ serverURL: URL, _ user: User) -> AppFeature.State {
            AppFeature.State(destination: .authenticated(.init(serverURL: serverURL, user: user)))
        }

        /// Switches to `next` while `me` and the account list are held, so the strict store sees the remount,
        /// then the refreshed list, then the confirmation, in that order.
        private struct AccountSwitch {
            let next: SessionCredentials
            let user: User
            let serverURL: URL
            let downloadScope: String
            let leaving: String
        }

        private func switchToAccount(
            _ store: Store,
            _ target: AccountSwitch,
            accountList: AsyncGate,
            confirmation: AsyncGate
        ) async {
            let (next, user, serverURL, downloadScope, leaving) = (
                target.next, target.user, target.serverURL, target.downloadScope, target.leaving
            )
            await store.send(.destination(.authenticated(.delegate(.activeAccountChanged(next)))))
            await store.receive(\.activateAccount) {
                $0.returnAccountID = leaving
                $0.destination = AppFixtures.optimistic(serverURL, username: next.username ?? "")
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, leaving)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            accountList.open()
            await store.receive(\.accountsRefreshed)
            confirmation.open()
            await store.receive(\.sessionValidationResponse) {
                $0.returnAccountID = nil
                $0.$downloadScope.withLock { $0 = downloadScope }
                $0.destination = AppFixtures.validated(serverURL, user)
            }
            await store.receiveSettingsUser(serverURL, user)
            await store.receive(\.accountsRefreshed)
        }

        @Test(
            "A fresh sign in from the login screen wipes every store and keeps only the certificates of servers with an account"
        )
        func freshSignIn() async {
            let wipeFinished = AsyncGate()
            let store = makeStore(AppFeature.State(destination: .unauthenticated(.init()))) {
                $0.clientCertificateClient.removeAll = { [recorder] origins in
                    try? await wipeFinished.wait()
                    recorder.record(.certificatesKept(origins))
                }
                $0.sessionScratchStore.purge = { [recorder] scope in
                    recorder.record(.scratchPurged(scope))
                    wipeFinished.open()
                }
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

            #expect(
                recorder.events.value == [
                    .thumbnailMemoryCleared, .directoryCacheCleared, .jsonCacheCleared, .previewCacheCleared,
                    .uploadThumbnailsCleared, .offlineFilesCleared, .scratchPurged(.keepingActiveTransfers),
                ] + WipeRecorder.prune(origins: [AppFixtures.originA], accounts: []),
                "scratch files keep active transfers and the certificate the sign in just used survives"
            )
        }

        @Test(
            "A sign in from the login screen keeps every account's files while another is stored, or the stored ones can't be read",
            arguments: [nil, [AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)]]
        )
        func signInKeepsTheOtherAccounts(stored: [SessionCredentials]?) async {
            let store = makeStore(AppFeature.State(destination: .unauthenticated(.init()))) {
                $0.authClient.listSessionsOrThrow = {
                    guard let stored else { throw AuthClientError.network(TestSession.cookieValue) }
                    return stored
                }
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

            let pruned = WipeRecorder.prune(
                origins: [AppFixtures.originA, AppFixtures.originB],
                accounts: [AppFixtures.accountB]
            )
            #expect(recorder.events.value == (stored == nil ? [] : pruned))
        }

        @Test(
            "Signing the last account out wipes every store, then removes the certificates, upload defaults and share uploads"
        )
        func lastSignOut() async {
            let store = makeStore(signedIn(AppFixtures.serverA, AppFixtures.userA))

            await store.send(.destination(.authenticated(.delegate(.activeAccountChanged(nil))))) {
                $0.destination = .unauthenticated(.init())
            }
            await store.receive(\.accountsRefreshed)

            await store.finish()

            #expect(recorder.events.value == WipeRecorder.fullTeardown + WipeRecorder.lastSignOutCredentialWipe)
        }

        @Test("Removing an account drops certificates for servers no remaining account uses")
        func accountRemovalPrunesCertificates() async throws {
            let remainingServer = try #require(URL(string: "\(TestHost.secondServerURLString):8443"))
            let remaining = AppFixtures.credentials(remainingServer, TestUser.bob)
            let confirmation = AsyncGate()
            let accountList = AsyncGate()
            let store = makeStore(signedIn(AppFixtures.serverA, AppFixtures.userA)) {
                $0.authClient.listSessions = {
                    try? await accountList.wait()
                    return []
                }
                $0.authClient.listSessionsOrThrow = { [remaining] in [remaining] }
                $0.authClient.me = { _ in
                    try await confirmation.wait()
                    return AppFixtures.userB
                }
            }

            await switchToAccount(
                store,
                AccountSwitch(
                    next: remaining,
                    user: AppFixtures.userB,
                    serverURL: remainingServer,
                    downloadScope: "f3431ef88b6625ded950bbeb20ea9249",
                    leaving: AppFixtures.accountA
                ),
                accountList: accountList,
                confirmation: confirmation
            )

            #expect(
                recorder.events.value == [.thumbnailMemoryCleared] + WipeRecorder.prune(
                    origins: [ClientCertificateOrigin(host: TestHost.secondServer, port: 8443)],
                    accounts: ["\(TestHost.secondServerURLString):8443|\(TestUser.bob)"]
                )
            )
        }

        #if os(iOS)
            private func installSaveToDevice(
                _ deps: inout DependencyValues,
                started: AsyncGate,
                discarded: LockIsolated<Int>,
                accountList: AsyncGate,
                confirmation: AsyncGate
            ) {
                deps.uuid = .incrementing
                deps.date = .constant(MockDate.date)
                deps.filesClient.flushDownloadConnections = {}
                deps.filesClient.downloadItem = { _, _, _ in
                    started.open()
                    try await suspendUntilCancelled()
                    throw CancellationError()
                }
                deps.deviceSaver = DeviceSaver(
                    saveToPhotos: { _, _ in },
                    stage: { url, _ in url },
                    discard: { _ in },
                    discardAll: { discarded.withValue { $0 += 1 } }
                )
                deps.authClient.listSessions = {
                    try? await accountList.wait()
                    return []
                }
                deps.authClient.me = { _ in
                    try await confirmation.wait()
                    return AppFixtures.userB
                }
            }

            private func photoItem() -> FileItem {
                FileItem(
                    name: TestFile.photo,
                    path: TestFolder.files,
                    dateModified: MockDate.date,
                    size: 10,
                    kind: TestKind.photo
                )
            }

            @Test("Switching accounts stops the Save to Device job of the account left and clears what it staged")
            func switchStopsTheLeftAccountsSaveToDevice() async {
                let confirmation = AsyncGate()
                let accountList = AsyncGate()
                let downloadStarted = AsyncGate()
                let discardedAll = LockIsolated(0)
                let item = photoItem()
                let job = DownloadQueueFeature.DownloadJob(id: UUID(0), item: item, status: .queued)
                let store = makeStore(signedIn(AppFixtures.serverA, AppFixtures.userA)) {
                    installSaveToDevice(
                        &$0, started: downloadStarted, discarded: discardedAll,
                        accountList: accountList, confirmation: confirmation
                    )
                }

                await store.send(.destination(.authenticated(.mainTab(.downloadQueue(.enqueue([item])))))) {
                    $0.destination.modify(\.authenticated) { $0.mainTab.downloadQueue.jobs = [job] }
                }
                await store.receive(\.destination.authenticated.mainTab.downloadQueue.startNextIfIdle) {
                    $0.destination.modify(\.authenticated) {
                        $0.mainTab.downloadQueue.jobs[id: UUID(0)]?.status = .running
                        $0.mainTab.downloadQueue.jobs[id: UUID(0)]?.startedAt = MockDate.date
                    }
                }
                await store.receive(\.destination.authenticated.mainTab.transfers.queueActivityChanged)
                try? await downloadStarted.wait()

                await switchToAccount(
                    store,
                    AccountSwitch(
                        next: AppFixtures.credentials(AppFixtures.serverB, TestUser.bob),
                        user: AppFixtures.userB,
                        serverURL: AppFixtures.serverB,
                        downloadScope: AppFixtures.downloadScopeB,
                        leaving: AppFixtures.accountA
                    ),
                    accountList: accountList,
                    confirmation: confirmation
                )
                await store.finish()

                #expect(discardedAll.value == 1)
                #expect(store.state.destination.authenticated?.mainTab.downloadQueue.jobs.isEmpty == true)
            }
        #endif

        @Test("Certificates are not pruned while Add Account is open, so its new certificate survives")
        func noPruneWhileAddingAccount() async {
            let confirmation = AsyncGate()
            let accountList = AsyncGate()
            var state = signedIn(AppFixtures.serverA, AppFixtures.userA)
            state.addAccount = LoginFormFeature.State()
            let credentialsB = AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
            let store = makeStore(state) {
                $0.authClient.listSessions = {
                    try? await accountList.wait()
                    return []
                }
                $0.authClient.me = { _ in
                    try await confirmation.wait()
                    return AppFixtures.userB
                }
            }

            await switchToAccount(
                store,
                AccountSwitch(
                    next: credentialsB,
                    user: AppFixtures.userB,
                    serverURL: AppFixtures.serverB,
                    downloadScope: AppFixtures.downloadScopeB,
                    leaving: AppFixtures.accountA
                ),
                accountList: accountList,
                confirmation: confirmation
            )

            #expect(
                recorder.events.value == [.thumbnailMemoryCleared],
                "only the decoded thumbnails shared by every account go, nothing is pruned"
            )
        }
    }
}
