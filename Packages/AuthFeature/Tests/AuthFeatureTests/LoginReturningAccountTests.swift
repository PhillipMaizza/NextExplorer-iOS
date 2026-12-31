import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct LoginReturningAccountTests {
    private typealias Support = LoginFormTestSupport

    private func account(on server: String) throws -> AccountSummary {
        try AccountSummary(
            id: TestAccount.username,
            username: TestAccount.username,
            serverURL: #require(URL(string: server)),
            isActive: false
        )
    }

    @Test("A session that ended brings back the address, the scheme and the name, never a password", arguments: [
        ("https://files.example.com", LoginFormFeature.URLScheme.https, "files.example.com"),
        ("http://192.168.1.4:3000", LoginFormFeature.URLScheme.http, "192.168.1.4:3000"),
    ])
    func endedSessionFillsTheForm(server: String, scheme: LoginFormFeature.URLScheme, host: String) throws {
        let state = try LoginFormFeature.State(endedSessionOf: account(on: server))

        #expect(state.scheme == scheme)
        #expect(state.host == host)
        #expect(state.identifier == TestAccount.username)
        #expect(state.password.isEmpty)
        #expect(state.notice == .sessionEnded)
        #expect(state.currentPage == .server)
    }

    @Test("An address typed with other capitals is the saved server, any other address stays as typed", arguments: [
        (LoginFormFeature.URLScheme.https, "files.example.com", "https://Files.example.com"),
        (.https, "FILES.example.com:443", "https://Files.example.com"),
        (.http, "files.example.com", "http://files.example.com"),
        (.https, "files.example.com:8443", "https://files.example.com:8443"),
        (.https, "Other.example.com", "https://Other.example.com"),
    ])
    func typedAddressMatchesTheSavedServer(
        scheme: LoginFormFeature.URLScheme,
        typed: String,
        expected: String
    ) throws {
        var state = LoginFormFeature.State(scheme: scheme, host: typed)
        state.savedServers = try [#require(URL(string: "https://Files.example.com"))]

        #expect(state.serverURL?.absoluteString == expected)
    }

    @Test("An account saved with capitals in its address keeps them when it signs in again")
    func savedCapitalsAreKept() throws {
        let saved = try #require(URL(string: "https://Files.example.com"))

        #expect(LoginFormFeature.State(unlocking: saved, identifier: TestAccount.username).serverURL == saved)
    }

    @Test("Switch account asks for the account that was already added")
    func switchAccountNamesTheAddedAccount() async throws {
        let added = try account(on: TestHost.nextExplorerURLString)
        let clock = TestClock()
        let store = Support.makeStore(Support.credentialsState(), clock: clock)
        let message = L10n.Login.errorAccountAlreadyAdded(added.displayName)

        await store.send(.accountAlreadyAdded(added)) {
            $0.alreadyAdded = added
            $0.errorMessage = message
        }
        await Support.revealError(store, clock: clock, message: message)
        await store.send(.switchAccountButtonTapped)
        await store.receive(.delegate(.switchAccountRequested(added.id)))
    }

    @Test("Switch account does nothing when no account was already added")
    func switchAccountWithoutAnAddedAccount() async {
        let store = Support.makeStore(Support.credentialsState(), clock: TestClock())

        await store.send(.switchAccountButtonTapped)
    }

    @Test("Only a server that can't be reached marks the address", arguments: [
        (AuthClientError.network("down"), true),
        (.rateLimited, false),
        (.server(statusCode: 500), false),
        (.clientCertificateRequired, false),
        (.sessionExpired, false),
    ])
    func onlyAnUnreachableServerBlamesTheAddress(error: AuthClientError, isAddress: Bool) {
        #expect(error.isUnreachable == isAddress)
    }
}
