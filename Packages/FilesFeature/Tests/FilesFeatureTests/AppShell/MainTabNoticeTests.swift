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
    @Test("Accounts signed out by the server are named in one notice, joined with and")
    func signedOutAccountsAreNamedInTheNotice() async {
        let store = makeStore()

        await store.send(.accountsSignedOut(["ann", "bo", "cy"])) {
            $0.signedOutNotice = L10n.Error.accountsSignedOut("ann, bo, and cy")
        }
    }

    @Test("Dismissing the signed out notice clears it")
    func dismissingTheSignedOutNotice() async {
        let store = makeStore(makeState { $0.signedOutNotice = "x" })

        await store.send(.signedOutNoticeDismissed) { $0.signedOutNotice = nil }
    }

    @Test("Add Account from the signed out notice clears it and asks the app to add an account")
    func addAccountFromTheSignedOutNotice() async {
        let store = makeStore(makeState { $0.signedOutNotice = "x" })

        await store.send(.signedOutAddAccountButtonTapped) { $0.signedOutNotice = nil }
        await store.receive(\.delegate)
    }

    @Test("A failed save shows its notice until it is dismissed")
    func theSaveFailedNoticeIsDismissed() async {
        let store = makeStore()

        await store.send(.saveFailed) { $0.saveFailedNotice = L10n.Common.saveFailed }
        await store.send(.saveFailedNoticeDismissed) { $0.saveFailedNotice = nil }
    }
}
