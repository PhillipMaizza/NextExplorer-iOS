import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabNoticeTests: MainTabTestSupport {
    private let ended = AccountSummary(
        id: "ann", username: "ann", serverURL: URL(string: "https://files.example.com")!, isActive: false
    )

    @Test("Accounts signed out by the server are kept for the notice")
    func signedOutAccountsAreKeptForTheNotice() async {
        let store = makeStore()

        await store.send(.accountsSignedOut([ended])) { $0.signedOutAccounts = [ended] }
    }

    @Test("Dismissing the signed out notice clears it")
    func dismissingTheSignedOutNotice() async {
        let store = makeStore(makeState { $0.signedOutAccounts = [ended] })

        await store.send(.signedOutNoticeDismissed) { $0.signedOutAccounts = [] }
    }

    @Test("Sign in from the signed out notice clears it and opens sign in for that server")
    func signInFromTheSignedOutNotice() async {
        let store = makeStore(makeState { $0.signedOutAccounts = [ended] })

        await store.send(.signedOutSignInButtonTapped) { $0.signedOutAccounts = [] }
        await store.receive(\.delegate.addAccountRequested, ended.serverURL)
    }

    @Test("A failed save shows its notice until it is dismissed")
    func theSaveFailedNoticeIsDismissed() async {
        let store = makeStore()

        await store.send(.saveFailed) { $0.saveFailedNotice = L10n.Common.saveFailed }
        await store.send(.saveFailedNoticeDismissed) { $0.saveFailedNotice = nil }
    }

    @Test("Sign in from a blocked transfer closes the queue and opens sign in for this server")
    func signInFromTheQueue() async {
        var state = makeState()
        state.transfers.transferSheet = .uploads
        let serverURL = state.settings.activeAccount.serverURL
        let store = makeStore(state)

        await store.send(.transferSignInButtonTapped)
        await store.receive(\.transfers.transferSheetPresented) { $0.transfers.transferSheet = nil }
        await store.receive(\.delegate.addAccountRequested, serverURL)
    }
}
