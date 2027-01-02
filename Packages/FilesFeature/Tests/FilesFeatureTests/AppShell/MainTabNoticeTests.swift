import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
@testable import FilesFeature
@testable import FilesServerSettings
@testable import FilesSettings
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabNoticeTests: MainTabTestSupport {
    private let ended = AccountSummary(
        id: "ann", username: "ann", serverURL: URL(string: TestHost.serverURLString)!, isActive: false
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

    @Test("Shared files given up on while the app is open are said after any other notice, once")
    func lostShareUploadsAreSaid() async {
        let store = makeStore(makeState { $0.saveFailedNotice = L10n.Common.saveFailed })
        @Shared(.lostShareUploads) var lost
        $lost.withLock { $0 = 2 }

        await store.send(.saveFailedNoticeDismissed) { $0.saveFailedNotice = nil }
        #expect(store.state.failureNotice == L10n.Uploads.barFailedMany(2))

        await store.send(.saveFailedNoticeDismissed) { $0.$lostShareUploads.withLock { $0 = 0 } }
        #expect(store.state.failureNotice == nil)
    }

    @Test("Add certificate from an error closes the queue and opens the certificate sheet in Settings")
    func addCertificateFromAnError() async {
        var state = makeState()
        state.transfers.transferSheet = .uploads
        let store = makeStore(state)

        await store.send(.addCertificateRequested) {
            $0.selectedTab = .settings
            $0.settings.$macCategory.withLock { $0 = .accounts }
        }
        await store.receive(\.transfers.transferSheetPresented) { $0.transfers.transferSheet = nil }
        await store.receive(\.settings.clientCertificateRequested) { $0.settings.pages = [.serverInfo] }
        await store.receive(\.settings.macCategorySelected)
        await store.receive(\.settings.security.clientCertificateButtonTapped) {
            $0.settings.security.clientCertificate = ClientCertificateOrigin(url: $0.settings.serverURL).map {
                ClientCertificateFeature.State(origin: $0, status: .loading)
            }
        }
    }

    @Test("Review certificate from an error closes the queue and checks the certificate in Settings")
    func reviewCertificateFromAnError() async {
        var state = makeState()
        state.transfers.transferSheet = .uploads
        let store = makeStore(state)
        store.dependencies.clientCertificateClient.inspectServer = { _ in .unreachable }

        await store.send(.certificateReviewRequested) {
            $0.selectedTab = .settings
            $0.settings.$macCategory.withLock { $0 = .accounts }
        }
        await store.receive(\.transfers.transferSheetPresented) { $0.transfers.transferSheet = nil }
        await store.receive(\.settings.serverCertificateRequested) { $0.settings.pages = [.serverInfo] }
        await store.receive(\.settings.macCategorySelected)
        await store.receive(\.settings.serverInfo.certificate.checkButtonTapped) {
            $0.settings.serverInfo.certificate.phase = .checking
        }
        await store.receive(\.settings.serverInfo.certificate.reviewed) {
            $0.settings.serverInfo.certificate.phase = .unreachable
        }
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
