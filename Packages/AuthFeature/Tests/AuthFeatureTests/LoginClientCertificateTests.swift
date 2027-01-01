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
struct LoginClientCertificateTests: LoginClientCertificateSupport {
    private typealias Store = TestStore<LoginFormFeature.State, LoginFormFeature.Action>

    @Test("Back to the server page keeps the installed certificate")
    func backKeepsInstalledCertificate() async {
        let store = makeStore(
            LoginFormFeature.State(
                currentPage: .credentials,
                host: TestHost.serverWithPort,
                certificate: .init(inUse: summary)
            ),
            clock: TestClock(),
            certificates: [origin: summary]
        )

        await store.send(.backButtonTapped) { $0.currentPage = .server }
        await store.receive(\.certificate.lookUpRequested)
    }

    @Test("The certificate stays while the origin does, and follows it when it changes")
    func hostEditFollowsTheInstalledCertificate() async {
        let store = makeStore(
            LoginFormFeature.State(host: TestHost.serverWithPort, certificate: .init(inUse: summary)),
            clock: TestClock(),
            certificates: [origin: summary]
        )

        await store.send(.binding(.set(\.host, "\(TestHost.serverWithPort)/"))) {
            $0.host = "\(TestHost.serverWithPort)/"
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.send(.binding(.set(\.host, TestHost.nextExplorer))) {
            $0.host = TestHost.nextExplorer
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.receive(\.certificate.inUseLoaded) { $0.certificate.inUse = nil }
        await store.send(.binding(.set(\.host, TestHost.serverWithPort))) {
            $0.host = TestHost.serverWithPort
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.receive(\.certificate.inUseLoaded) { $0.certificate.inUse = summary }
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
            $0.certificate.prompt = .init(origin: origin, kind: failure.kind)
        }
        await store.receive(\.certificate.lookUpRequested)
        await LoginFormTestSupport.revealError(store, clock: clock, message: failure.message)
        await clock.advance(by: .seconds(1))
        await store.receive(\.revertToIdle) { $0.connectionPhase = .idle }

        await store.send(.certificate(.buttonTapped)) {
            $0.certificate.destination = .sheet(ClientCertificateFeature.State(origin: origin))
        }
    }

    @Test("Installing a certificate closes the sheet and retries the connection on its own")
    func installRetries() async {
        let clock = TestClock()
        let store = makeStore(
            LoginFormFeature.State(
                host: TestHost.serverWithPort,
                certificate: .init(
                    prompt: .init(origin: origin, kind: .missing),
                    destination: .sheet(ClientCertificateFeature.State(origin: origin, status: .empty))
                )
            ),
            clock: clock,
            certificates: [origin: summary],
            fetchStatus: { [passwordOnly] _ in passwordOnly }
        )

        await store.send(.certificate(.destination(.presented(.sheet(.delegate(.installed(summary))))))) {
            $0.certificate.destination = nil
            $0.certificate.prompt = nil
            $0.certificate.inUse = summary
        }
        await store.receive(.certificate(.delegate(.installed)))
        await store.receive(\.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.success) {
            $0.connectionPhase = .success
            $0.authStatus = passwordOnly
        }
        await store.receive(\.certificate.lookUpRequested)
        await finishSuccessBeat(store, clock: clock)
    }

    @Test("A connection test that later succeeds drops the certificate offer")
    func successClearsPrompt() async {
        let clock = TestClock()
        let store = makeStore(
            LoginFormFeature.State(
                connectionPhase: .testing,
                host: TestHost.serverWithPort,
                certificate: .init(prompt: .init(origin: origin, kind: .missing))
            ),
            clock: clock
        )

        await store.send(.testConnectionResponse(.success(passwordOnly))) {
            $0.authStatus = passwordOnly
            $0.certificate.prompt = nil
            $0.connectionPhase = .success
        }
        await store.receive(\.certificate.lookUpRequested)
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
            RedirectCase(
                typed: LoginCertificateConstants.serverWithOtherPort,
                answeredPort: nil,
                expected: TestHost.server
            ),
            RedirectCase(
                typed: LoginCertificateConstants.serverWithOtherPort,
                answeredPort: 9443,
                expected: "\(TestHost.server):9443"
            ),
            RedirectCase(typed: TestHost.serverWithPort, answeredPort: 8443, expected: TestHost.serverWithPort),
            RedirectCase(typed: TestHost.server, answeredPort: nil, expected: TestHost.server),
            RedirectCase(typed: TestHost.server, answeredPort: 8443, expected: TestHost.serverWithPort),
            RedirectCase(typed: "http://\(TestHost.server):8080/path", answeredPort: nil, expected: TestHost.server),
            RedirectCase(typed: "[::1]:8080", answeredPort: 9443, expected: "[::1]:9443"),
            RedirectCase(
                typed: LoginCertificateConstants.lanHostWithPort,
                answeredPort: nil,
                expected: LoginCertificateConstants.lanHost
            ),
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
        await store.receive(\.certificate.lookUpRequested)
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
            LoginFormFeature.State(
                connectionPhase: .testing,
                scheme: .http,
                host: LoginCertificateConstants.serverWithOtherPort
            ),
            clock: clock
        )

        await store.send(.testConnectionResponse(.success(status))) {
            $0.authStatus = status
            $0.connectionPhase = .success
        }
        await store.receive(\.certificate.lookUpRequested)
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
        await store.receive(\.certificate.lookUpRequested)
        await finishSuccessBeat(store, clock: clock)
    }
}

enum LoginCertificateConstants {
    static let lanHost = "192.168.1.5"
    static let lanHostWithPort = "192.168.1.5:3000"
    static let serverWithOtherPort = "\(TestHost.server):8080"
}
