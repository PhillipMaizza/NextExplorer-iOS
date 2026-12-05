import AuthClient
@testable import AuthFeature
import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

@MainActor
@Suite("LoginFormFeature client certificates", .isolatedDependencies)
struct LoginClientCertificateTests {
    private typealias Store = TestStore<LoginFormFeature.State, LoginFormFeature.Action>

    private let origin = ClientCertificateOrigin(host: TestHost.server, port: 8443)
    private let summary = ClientCertificateSummary(subject: TestCertificate.subject)
    private let passwordOnly = AuthStatus(localEnabled: true, oidcEnabled: false)

    private func makeStore(
        _ state: LoginFormFeature.State,
        clock: TestClock<Duration>,
        certificates: [ClientCertificateOrigin: ClientCertificateSummary] = [:],
        fetchStatus: @escaping @Sendable (URL) async throws -> AuthStatus = { _ in
            throw AuthClientError.network("unused")
        }
    ) -> Store {
        TestStore(initialState: state) {
            LoginFormFeature()
        } withDependencies: {
            $0.authClient.fetchStatus = fetchStatus
            $0.continuousClock = clock
            $0.clientCertificateClient = .inMemory(certificates)
        }
    }

    /// Lets a successful connection test run its success beat and move on to the credentials page.
    private func finishSuccessBeat(_ store: Store, clock: TestClock<Duration>) async {
        await clock.advance(by: .seconds(0.5))
        await store.receive(\.advanceToCredentials) { $0.currentPage = .credentials }
    }

    @Test("Back to the server page finds the installed certificate again")
    func backKeepsInstalledCertificate() async {
        let store = makeStore(
            LoginFormFeature.State(
                currentPage: .credentials,
                host: TestHost.serverWithPort,
                certificateInUse: summary
            ),
            clock: TestClock(),
            certificates: [origin: summary]
        )

        await store.send(.backButtonTapped) {
            $0.currentPage = .server
            $0.certificateInUse = nil
        }
        await store.receive(\.certificateInUseLoaded) { $0.certificateInUse = summary }
    }

    @Test("Editing the address drops another server's certificate and finds this server's again")
    func hostEditFollowsTheInstalledCertificate() async {
        let store = makeStore(
            LoginFormFeature.State(host: TestHost.serverWithPort, certificateInUse: summary),
            clock: TestClock(),
            certificates: [origin: summary]
        )

        await store.send(.hostChanged(TestHost.nextExplorer)) {
            $0.host = TestHost.nextExplorer
            $0.certificateInUse = nil
        }
        await store.send(.hostChanged(TestHost.serverWithPort)) {
            $0.host = TestHost.serverWithPort
        }
        await store.receive(\.certificateInUseLoaded) { $0.certificateInUse = summary }
    }

    struct CertificateFailure: Sendable {
        let error: AuthClientError
        let message: String
        let kind: LoginFormFeature.CertificatePrompt.Kind
    }

    nonisolated static let failures = [
        CertificateFailure(
            error: .clientCertificateRequired,
            message: L10n.Login.errorClientCertificateRequired,
            kind: .missing
        ),
        CertificateFailure(
            error: .clientCertificateRejected,
            message: L10n.Login.errorClientCertificateRejected,
            kind: .rejected
        ),
    ]

    @Test(
        "A server that wants or refuses a certificate offers the sheet, and the offer outlives the error text",
        arguments: failures
    )
    func certificateFailureOffersSheet(_ failure: CertificateFailure) async {
        let clock = TestClock()
        let store = makeStore(
            LoginFormFeature.State(host: TestHost.serverWithPort),
            clock: clock,
            fetchStatus: { _ in throw failure.error }
        )

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.failure) {
            $0.connectionPhase = .failure
            $0.errorMessage = failure.message
            $0.certificatePrompt = .init(origin: origin, kind: failure.kind)
        }
        await clock.advance(by: .seconds(1))
        await store.receive(\.revertToIdle) { $0.connectionPhase = .idle }

        await store.send(.clientCertificateButtonTapped) {
            $0.clientCertificate = ClientCertificateFeature.State(origin: origin)
        }
    }

    @Test("Installing a certificate closes the sheet and retries the connection on its own")
    func installRetries() async {
        let clock = TestClock()
        let store = makeStore(
            LoginFormFeature.State(
                host: TestHost.serverWithPort,
                certificatePrompt: .init(origin: origin, kind: .missing),
                clientCertificate: ClientCertificateFeature.State(origin: origin, status: .empty)
            ),
            clock: clock,
            fetchStatus: { [passwordOnly] _ in passwordOnly }
        )

        await store.send(.clientCertificate(.presented(.delegate(.installed(summary))))) {
            $0.clientCertificate = nil
            $0.certificatePrompt = nil
            $0.certificateInUse = summary
        }
        await store.receive(\.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.success) {
            $0.connectionPhase = .success
            $0.authStatus = passwordOnly
        }
        await finishSuccessBeat(store, clock: clock)
    }

    @Test("A connection test that later succeeds drops the certificate offer")
    func successClearsPrompt() async {
        let clock = TestClock()
        let store = makeStore(
            LoginFormFeature.State(
                connectionPhase: .testing,
                host: TestHost.serverWithPort,
                certificatePrompt: .init(origin: origin, kind: .missing)
            ),
            clock: clock
        )

        await store.send(.testConnectionResponse(.success(passwordOnly))) {
            $0.authStatus = passwordOnly
            $0.certificatePrompt = nil
            $0.connectionPhase = .success
        }
        await finishSuccessBeat(store, clock: clock)
    }

    struct RedirectCase: Sendable {
        let typed: String
        let answeredPort: Int?
        let expected: String
    }

    @Test(
        "A redirect to https carries the answered port, not the typed one",
        arguments: [
            RedirectCase(typed: Constants.serverWithOtherPort, answeredPort: nil, expected: TestHost.server),
            RedirectCase(typed: Constants.serverWithOtherPort, answeredPort: 9443, expected: "\(TestHost.server):9443"),
            RedirectCase(typed: TestHost.serverWithPort, answeredPort: 8443, expected: TestHost.serverWithPort),
            RedirectCase(typed: TestHost.server, answeredPort: nil, expected: TestHost.server),
            RedirectCase(typed: TestHost.server, answeredPort: 8443, expected: TestHost.serverWithPort),
            RedirectCase(typed: "http://\(TestHost.server):8080/path", answeredPort: nil, expected: TestHost.server),
            RedirectCase(typed: "[::1]:8080", answeredPort: 9443, expected: "[::1]:9443"),
            RedirectCase(typed: Constants.lanHostWithPort, answeredPort: nil, expected: Constants.lanHost),
        ]
    )
    func httpRedirectCarriesThePort(_ testCase: RedirectCase) async {
        let clock = TestClock()
        let status = AuthStatus(
            localEnabled: true,
            oidcEnabled: false,
            isRedirectedToHTTPS: true,
            redirectedPort: testCase.answeredPort
        )
        let store = makeStore(
            LoginFormFeature.State(connectionPhase: .testing, scheme: .http, host: testCase.typed),
            clock: clock
        )

        await store.send(.testConnectionResponse(.success(status))) {
            $0.authStatus = status
            $0.scheme = .https
            $0.host = testCase.expected
            $0.connectionPhase = .success
        }
        await finishSuccessBeat(store, clock: clock)
    }

    @Test("Without a redirect the typed host and port stay as they are")
    func noRedirectKeepsTheTypedAddress() async {
        let clock = TestClock()
        let status = AuthStatus(
            localEnabled: true,
            oidcEnabled: false,
            isRedirectedToHTTPS: false,
            redirectedPort: 9443
        )
        let store = makeStore(
            LoginFormFeature.State(connectionPhase: .testing, scheme: .http, host: Constants.serverWithOtherPort),
            clock: clock
        )

        await store.send(.testConnectionResponse(.success(status))) {
            $0.authStatus = status
            $0.connectionPhase = .success
        }
        await finishSuccessBeat(store, clock: clock)
    }

    @Test("A redirect on a host that isn't a valid address switches to https but leaves the field alone")
    func redirectOnAnInvalidHostKeepsIt() async {
        let clock = TestClock()
        let status = AuthStatus(localEnabled: true, oidcEnabled: false, isRedirectedToHTTPS: true, redirectedPort: 9443)
        let store = makeStore(
            LoginFormFeature.State(connectionPhase: .testing, scheme: .http, host: AuthFeatureTestValue.invalidHost),
            clock: clock
        )

        await store.send(.testConnectionResponse(.success(status))) {
            $0.authStatus = status
            $0.scheme = .https
            $0.connectionPhase = .success
        }
        await finishSuccessBeat(store, clock: clock)
    }

    @Test("A server with a certificate in use shows it, and Change opens the sheet for it")
    func certificateInUseAndChange() async {
        let clock = TestClock()
        let store = makeStore(
            LoginFormFeature.State(host: TestHost.serverWithPort),
            clock: clock,
            certificates: [origin: summary],
            fetchStatus: { [passwordOnly] _ in passwordOnly }
        )

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.success) {
            $0.connectionPhase = .success
            $0.authStatus = passwordOnly
        }
        await store.receive(\.certificateInUseLoaded) { $0.certificateInUse = summary }
        await store.send(.changeClientCertificateTapped) {
            $0.clientCertificate = ClientCertificateFeature.State(origin: origin, status: .installed(summary))
        }
        await store.send(.clientCertificate(.presented(.delegate(.removed)))) {
            $0.certificateInUse = nil
        }
        await finishSuccessBeat(store, clock: clock)
    }

    @Test("Editing the address drops the certificate offer and the certificate in use")
    func hostChangeClearsPrompt() async {
        let store = makeStore(
            LoginFormFeature.State(
                host: TestHost.serverWithPort,
                certificatePrompt: .init(origin: origin, kind: .missing),
                certificateInUse: summary
            ),
            clock: TestClock()
        )

        await store.send(.hostChanged("\(TestHost.server):844")) {
            $0.host = "\(TestHost.server):844"
            $0.certificatePrompt = nil
            $0.certificateInUse = nil
        }
    }

    @Test("The text field re-reporting the same address keeps the certificate offer")
    func unchangedHostKeepsPrompt() async {
        let store = makeStore(
            LoginFormFeature.State(
                host: TestHost.serverWithPort,
                certificatePrompt: .init(origin: origin, kind: .missing)
            ),
            clock: TestClock()
        )

        await store.send(.hostChanged(TestHost.serverWithPort))
    }

    struct PromptCase: Sendable {
        let error: AuthClientError
        let scheme: LoginFormFeature.URLScheme
        let host: String
        let expected: LoginFormFeature.CertificatePrompt?
    }

    @Test(
        "Only certificate failures on a valid address offer a certificate, keyed by the lowercased host and port",
        arguments: [
            PromptCase(error: .network("x"), scheme: .https, host: TestHost.shortHost, expected: nil),
            PromptCase(error: .rateLimited, scheme: .https, host: TestHost.shortHost, expected: nil),
            PromptCase(
                error: .clientCertificateRequired,
                scheme: .https,
                host: AuthFeatureTestValue.invalidHost,
                expected: nil
            ),
            PromptCase(
                error: .clientCertificateRequired,
                scheme: .https,
                host: "A.com",
                expected: .init(origin: .init(host: TestHost.shortHost, port: 443), kind: .missing)
            ),
            PromptCase(
                error: .clientCertificateRejected,
                scheme: .https,
                host: TestHost.shortHost,
                expected: .init(origin: .init(host: TestHost.shortHost, port: 443), kind: .rejected)
            ),
            PromptCase(
                error: .clientCertificateRequired,
                scheme: .http,
                host: Constants.lanHostWithPort,
                expected: .init(origin: .init(host: Constants.lanHost, port: 3000), kind: .missing)
            ),
        ]
    )
    func certificatePrompt(_ testCase: PromptCase) {
        #expect(LoginFormFeature
            .certificatePrompt(for: testCase.error, scheme: testCase.scheme, host: testCase.host) == testCase.expected)
    }

    struct KindCase: Sendable {
        let kind: LoginFormFeature.CertificatePrompt.Kind
        let title: String
        let noteKind: DSNote.Kind
    }

    @Test(
        "A missing certificate offers Add with an info note, a refused one offers Manage with an error",
        arguments: [
            KindCase(kind: .missing, title: L10n.Login.addClientCertificate, noteKind: .info),
            KindCase(kind: .rejected, title: L10n.Login.manageClientCertificate, noteKind: .error),
        ]
    )
    func certificateKindPresentation(_ testCase: KindCase) {
        #expect(testCase.kind.title == testCase.title)
        #expect(testCase.kind.noteKind == testCase.noteKind)
    }

    @Test("Every certificate kind is covered by the presentation cases")
    func certificateKindsCovered() {
        #expect(LoginFormFeature.CertificatePrompt.Kind.allCases.count == 2)
    }
}

private enum Constants {
    static let lanHost = "192.168.1.5"
    static let lanHostWithPort = "192.168.1.5:3000"
    static let serverWithOtherPort = "\(TestHost.server):8080"
}
