import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Testing
import TestUtils

/// Shared setup for the login form reducer suites: one store builder, one signed in state and the
/// exact log entry shape, so no suite repeats them.
@MainActor
enum LoginFormTestSupport {
    typealias Store = TestStore<LoginFormFeature.State, LoginFormFeature.Action>

    nonisolated static let host = TestHost.nextExplorer
    nonisolated static let serverURL = TestHost.nextExplorerURLString
    nonisolated static let passwordOnly = AuthStatus(localEnabled: true, oidcEnabled: false)
    nonisolated static let user = User(id: "1", username: TestAccount.username, email: nil, roles: [])

    static func makeStore(
        _ state: LoginFormFeature.State,
        clock: TestClock<Duration>,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> Store {
        TestStore(initialState: state) {
            LoginFormFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.loginLogDate = { MockDate.date }
            configure(&$0)
        }
    }

    static func credentialsState(
        identifier: String = TestUser.asmith,
        password: String = TestAccount.password
    ) -> LoginFormFeature.State {
        LoginFormFeature.State(
            currentPage: .credentials,
            host: host,
            identifier: identifier,
            password: password,
            authStatus: passwordOnly
        )
    }

    /// Lets a sign in that succeeds run its minimum spinner time and its success beat, then expects
    /// the hand off to the app.
    static func finishSuccessfulSubmit(
        _ store: Store,
        clock: TestClock<Duration>,
        user: User,
        viaSecondFactor: Bool = false
    ) async throws {
        await clock.advance(by: .seconds(0.25))
        if viaSecondFactor {
            try await store.receive(.secondFactor(.delegate(.signedIn(user, url(serverURL))))) {
                $0.secondFactor.phase = .success
            }
        } else {
            await store.receive(\.submitSucceeded) { $0.submitPhase = .success }
        }
        await clock.advance(by: .seconds(0.5))
        try await store.receive(.delegate(.authenticated(user, url(serverURL))))
    }

    static func revealError(
        _ store: Store,
        clock: TestClock<Duration>,
        message: String,
        highlighting fields: LoginFormFeature.InvalidFieldHighlight? = nil
    ) async {
        await clock.advance(by: .seconds(0.4))
        await store.receive(.errorRevealed(message)) {
            $0.errorReveal = .shown(message: message, highlight: fields ?? $0.invalidFieldHighlight)
        }
    }

    static func expireFieldHighlight(_ store: Store, clock: TestClock<Duration>) async {
        await clock.advance(by: .seconds(2))
        guard case let .shown(_, highlight) = store.state.errorReveal, highlight != .none else {
            await store.receive(\.invalidFieldHighlightExpired)
            return
        }
        await store.receive(\.invalidFieldHighlightExpired) {
            $0.errorReveal = .shown(message: $0.displayedErrorMessage ?? "", highlight: .none)
        }
    }

    static func expireSubmitError(_ store: Store, clock: TestClock<Duration>) async {
        await clock.advance(by: .seconds(1))
        await store.receive(\.revertSubmitToIdle) { $0.submitPhase = .idle }
    }

    static func expireCodeError(_ store: Store, clock: TestClock<Duration>) async {
        await clock.advance(by: .seconds(1))
        await store.receive(\.secondFactor.failureDisplayElapsed) { $0.secondFactor.phase = .idle }
    }

    static func url(_ string: String) throws -> URL {
        try #require(URL(string: string))
    }

    static func entry(_ text: String, isProblem: Bool = false) -> LoginDiagnostics.Entry {
        LoginDiagnostics.Entry(timestamp: MockDate.date, text: text, isProblem: isProblem)
    }
}
