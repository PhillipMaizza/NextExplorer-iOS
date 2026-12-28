@testable import AppFeature
import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import FilesSettings
import FilesSupport
import Foundation
import Localization
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("AppFeature incoming files and added accounts", .isolatedDependencies)
    struct AppIncomingAndAddAccountTests: AppRoutingSuite {
        let recorder = WipeRecorder()

        private func updateReview(
            _ state: inout AppFeature.State,
            _ update: (inout UploadReviewFeature.State?) -> Void
        ) {
            state.destination.modify(\.authenticated) { update(&$0.mainTab.browse.root.uploads.uploadReview) }
        }

        @Test("Files shared in while signed out wait in the inbox")
        func incomingFilesWhileSignedOutAreQueued() async {
            let scan = URL(fileURLWithPath: Constants.scanPath)
            let store = makeStore(AppFeature.State(destination: .unauthenticated(.init())))

            await store.send(.incomingFiles([scan])) {
                $0.$sharedFileInbox.withLock { $0 = [scan] }
            }
        }

        @Test(
            "Files shared in while signed in go straight to the tab shell, which drains the inbox and stages them for review"
        )
        func incomingFilesWhileSignedInAreHandedOver() async {
            let scan = URL(fileURLWithPath: Constants.scanPath)
            let prepared = PickedFile(id: TestID.uuid(), fileURL: scan, fileName: TestFile.scannedPDF, size: 10)
            let stagedURLs = LockIsolated<[URL]>([])
            let store = makeStore(authenticated(AppFixtures.serverA, AppFixtures.userA)) {
                $0.uploadStaging.stageDocuments = { urls in
                    stagedURLs.setValue(urls)
                    return AsyncStream { continuation in
                        continuation.yield(prepared)
                        continuation.finish()
                    }
                }
            }

            await store.send(.incomingFiles([scan])) { $0.$sharedFileInbox.withLock { $0 = [] } }
            await store.receive(\.destination.authenticated.mainTab.sharedFilesReceived)
            await store.receive(\.destination.authenticated.mainTab.browse.receiveSharedFiles)
            await store.receive(\.destination.authenticated.mainTab.browse.root.uploads.receiveSharedFiles)
            await store.receive(\.destination.authenticated.mainTab.browse.root.uploads.delegate.reviewWanted)
            await store.receive(\.destination.authenticated.mainTab.browse.root.uploads.reviewSharedFiles) {
                updateReview(&$0) {
                    $0 = UploadReviewFeature.State(serverURL: AppFixtures.serverA, startingDestination: "")
                }
            }
            await store.receive(\.destination.authenticated.mainTab.browse.root.uploads.uploadReview.presented.stage) {
                updateReview(&$0) { $0?.preparingCount = 1 }
            }
            await store
                .receive(\.destination.authenticated.mainTab.browse.root.uploads.uploadReview.presented.filePrepared) {
                    updateReview(&$0) {
                        $0?.files = [prepared]
                        $0?.preparingCount = 0
                    }
                }
            await store
                .receive(
                    \.destination.authenticated.mainTab.browse.root.uploads.uploadReview.presented
                        .stagingBatchFinished
                )

            await store.finish()

            #expect(stagedURLs.value == [scan])
        }

        @Test("A non file URL is ignored")
        func incomingNonFileURLIsIgnored() async throws {
            let web = try #require(URL(string: "\(TestHost.exampleURLString)/doc.pdf"))
            let store = makeStore(AppFeature.State(destination: .unauthenticated(.init())))

            await store.send(.incomingFiles([web]))
        }

        private var addedAccountB: AppFeature.AddedAccount {
            AppFeature.AddedAccount(user: AppFixtures.userB, serverURL: AppFixtures.serverB)
        }

        @Test("Adding an account adopts it once the sheet is dismissed, without wiping caches")
        func addAccountAdoptsWithoutClearingCache() async {
            var state = authenticated(AppFixtures.serverA, AppFixtures.userA)
            state.addAccount = LoginFormFeature.State()
            let accountList = AsyncGate()
            let store = makeStore(state) {
                $0.authClient.listSessions = {
                    try? await accountList.wait()
                    return []
                }
                $0.authClient.listSessionsOrThrow = { [credentialsA, credentialsB] in [credentialsA, credentialsB] }
                $0.authClient.switchAccount = { [credentialsB] id in id == AppFixtures.accountB ? credentialsB : nil }
            }

            await store.send(.addAccount(.presented(.delegate(.authenticated(
                AppFixtures.userB,
                AppFixtures.serverB
            ))))) {
                $0.addAccount = nil
                $0.pendingAddedAccount = addedAccountB
            }

            #expect(recorder.events.value.isEmpty, "nothing is adopted or wiped while the sheet is still dismissing")

            await store.send(.addAccountSheetDismissed)
            await store.receive(\.addedAccountOpened) {
                $0.pendingAddedAccount = nil
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeB }
                $0.destination = AppFixtures.confirmed(AppFixtures.serverB, AppFixtures.userB)
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            accountList.open()
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(
                recorder.events.value == [.thumbnailMemoryCleared] + WipeRecorder.prune(
                    origins: [AppFixtures.originA, AppFixtures.originB], accounts: [
                        AppFixtures.accountA,
                        AppFixtures.accountB,
                    ]
                )
            )
        }

        @Test("Closing the sheet before the new account opens keeps the current account and lists the new one")
        func closingTheSheetEarlyStaysOnTheCurrentAccount() async {
            var state = authenticated(AppFixtures.serverA, AppFixtures.userA)
            state.addAccount = LoginFormFeature.State()
            let store = makeStore(state) {
                $0.authClient.listSessions = { [credentialsA, credentialsB] in [credentialsA, credentialsB] }
                $0.authClient.activeAccountID = { AppFixtures.accountA }
            }

            await store.send(.addAccount(.dismiss)) { $0.addAccount = nil }
            await store.send(.addAccountSheetDismissed)
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [AppFixtures.summaryA, AccountSummary(credentialsB, isActive: false)] }
            }

            #expect(store.state.currentAccountID == AppFixtures.accountA)
        }

        @Test("An added account that cannot be opened leaves the current one on screen and says so")
        func anAddedAccountThatCannotOpenSaysSo() async {
            var state = authenticated(AppFixtures.serverA, AppFixtures.userA)
            state.pendingAddedAccount = addedAccountB
            let store = makeStore(state) {
                $0.authClient.switchAccount = { _ in throw AuthClientError.keychain("locked") }
                $0.authClient.listSessions = { [] }
            }

            await store.send(.addAccountSheetDismissed)
            await store.receive(\.addedAccountOpened) { $0.pendingAddedAccount = nil }
            await store.receive(\.destination.authenticated.mainTab.saveFailed) {
                guard var authenticated = $0.destination.authenticated else { return }
                authenticated.mainTab.saveFailedNotice = L10n.Common.saveFailed
                $0.destination = .authenticated(authenticated)
            }
            await store.receive(\.accountsRefreshed)
        }

        @Test("Adding an account on a known server opens its sign in page and checks the server behind it")
        func addAccountOnKnownServer() async {
            let store = makeStore(authenticated(AppFixtures.serverA, AppFixtures.userA)) {
                $0.authClient.fetchStatus = { _ in try await Task.never() }
                $0.continuousClock = TestClock()
            }

            await store.send(.destination(.authenticated(.delegate(.addAccountRequested(on: AppFixtures.serverB))))) {
                $0.addAccount = LoginFormFeature.State(knownServer: AppFixtures.serverB)
                $0.addAccount?.currentPage = .credentials
            }
            await store.receive(\.addAccount.presented.testConnectionButtonTapped) {
                $0.addAccount?.connectionPhase = .testing
            }
            await store.send(.addAccount(.dismiss)) {
                $0.addAccount = nil
            }

            #expect(LoginFormFeature.State(knownServer: AppFixtures.serverB).browserSession == .ephemeral)
        }

        @Test("Signing in again as an account already on the device is refused and the active one stays")
        func addAccountRefusesExistingAccount() async {
            let summaryA = AccountSummary(credentialsA, isActive: true)
            let summaryB = AccountSummary(credentialsB, isActive: false)
            var state = authenticated(AppFixtures.serverA, AppFixtures.userA)
            state.addAccount = LoginFormFeature.State(knownServer: AppFixtures.serverB)
            state.$accounts.withLock { $0 = [summaryA, summaryB] }
            let switchedTo = LockIsolated<[String]>([])
            let clock = TestClock()
            let store = makeStore(state) {
                $0.continuousClock = clock
                $0.authClient.switchAccount = { [credentialsA] accountID in
                    switchedTo.withValue { $0.append(accountID) }
                    return credentialsA
                }
                $0.authClient.listSessions = { [credentialsA, credentialsB] in [credentialsA, credentialsB] }
                $0.authClient.activeAccountID = { AppFixtures.accountA }
            }

            await store.send(.addAccount(.presented(.delegate(.authenticated(AppFixtures.userB, AppFixtures.serverB)))))
            await store.receive(\.addAccount.presented.accountAlreadyAdded) {
                $0.addAccount?.currentPage = .credentials
                $0.addAccount?.alreadyAdded = summaryB
                $0.addAccount?.errorMessage = L10n.Login.errorAccountAlreadyAdded(summaryB.displayName)
            }
            await store.receive(\.accountsRefreshed)
            await clock.advance(by: .seconds(0.4))
            await store.receive(\.addAccount.presented.errorRevealed) {
                $0.addAccount?.errorReveal = .shown(
                    message: L10n.Login.errorAccountAlreadyAdded(summaryB.displayName),
                    highlight: .none
                )
            }

            #expect(switchedTo.value == [AppFixtures.accountA])
            #expect(recorder.events.value.isEmpty)
        }

        @Test("An account that cannot be made active again after a refused add shows the save notice")
        func addAccountRefusalWithoutRestore() async {
            let summaryA = AccountSummary(credentialsA, isActive: true)
            let summaryB = AccountSummary(credentialsB, isActive: false)
            var state = authenticated(AppFixtures.serverA, AppFixtures.userA)
            state.addAccount = LoginFormFeature.State(knownServer: AppFixtures.serverB)
            state.$accounts.withLock { $0 = [summaryA, summaryB] }
            let clock = TestClock()
            let store = makeStore(state) {
                $0.continuousClock = clock
                $0.authClient.switchAccount = { _ in throw AuthClientError.network(TestSession.cookieValue) }
                $0.authClient.listSessions = { [credentialsA, credentialsB] in [credentialsA, credentialsB] }
                $0.authClient.activeAccountID = { AppFixtures.accountA }
            }

            await store.send(.addAccount(.presented(.delegate(.authenticated(AppFixtures.userB, AppFixtures.serverB)))))
            await store.receive(\.addAccount.presented.accountAlreadyAdded) {
                $0.addAccount?.currentPage = .credentials
                $0.addAccount?.alreadyAdded = summaryB
                $0.addAccount?.errorMessage = L10n.Login.errorAccountAlreadyAdded(summaryB.displayName)
            }
            await store.receive(\.destination.authenticated.mainTab.saveFailed) {
                guard var authenticated = $0.destination.authenticated else { return }
                authenticated.mainTab.saveFailedNotice = L10n.Common.saveFailed
                $0.destination = .authenticated(authenticated)
            }
            await store.receive(\.accountsRefreshed)
            await clock.advance(by: .seconds(0.4))
            await store.receive(\.addAccount.presented.errorRevealed) {
                $0.addAccount?.errorReveal = .shown(
                    message: L10n.Login.errorAccountAlreadyAdded(summaryB.displayName),
                    highlight: .none
                )
            }
        }
    }
}

private enum Constants {
    static let scanPath = "/tmp/Scan.pdf"
}
