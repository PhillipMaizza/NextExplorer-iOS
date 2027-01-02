import AuthClient
@testable import AuthFeature
import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import Foundation
import NetworkClient
import Testing
import TestUtils

@MainActor
@Suite("LoginFormFeature client certificate prompts", .isolatedDependencies)
struct LoginClientCertificatePromptTests: LoginClientCertificateSupport {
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
        await store.receive(\.certificate.lookUpRequested)
        await store.receive(\.certificate.inUseLoaded) { $0.certificate.inUse = summary }
        await store.send(.changeClientCertificateButtonTapped)
        await store.receive(\.certificate.changeButtonTapped) {
            $0.certificate.destination = .sheet(ClientCertificateFeature.State(
                origin: origin,
                status: .installed(summary)
            ))
        }
        await store.send(.certificate(.destination(.presented(.sheet(.delegate(.removed)))))) {
            $0.certificate.inUse = nil
        }
        await finishSuccessBeat(store, clock: clock)
    }

    @Test("Editing the address drops the certificate offer and the certificate in use")
    func hostChangeClearsPrompt() async {
        let store = makeStore(
            LoginFormFeature.State(
                host: TestHost.serverWithPort,
                certificate: .init(prompt: .init(origin: origin, kind: .missing), inUse: summary)
            ),
            clock: TestClock()
        )

        await store.send(.binding(.set(\.host, "\(TestHost.server):844"))) {
            $0.host = "\(TestHost.server):844"
            $0.certificate.prompt = nil
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.receive(\.certificate.inUseLoaded) { $0.certificate.inUse = nil }
    }

    @Test("The text field re-reporting the same address keeps the certificate offer")
    func unchangedHostKeepsPrompt() async {
        let store = makeStore(
            LoginFormFeature.State(
                host: TestHost.serverWithPort,
                certificate: .init(prompt: .init(origin: origin, kind: .missing))
            ),
            clock: TestClock()
        )

        await store.send(.binding(.set(\.host, TestHost.serverWithPort)))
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
                host: LoginCertificateConstants.lanHostWithPort,
                expected: .init(origin: .init(host: LoginCertificateConstants.lanHost, port: 3000), kind: .missing)
            ),
        ]
    )
    func certificatePrompt(_ testCase: PromptCase) {
        #expect(LoginFormFeature
            .certificatePrompt(for: testCase.error, scheme: testCase.scheme, host: testCase.host) == testCase.expected)
    }
}
