import AuthClient
@testable import AuthFeature
import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

@MainActor
@Suite("Trusting a server the system does not", .isolatedDependencies)
struct LoginServerTrustTests: LoginClientCertificateSupport {
    private var certificate: PresentedCertificate {
        PresentedCertificate(
            subject: TestHost.nasLocal,
            certificateData: Data("certificate".utf8),
            publicKey: Data("key".utf8),
            origin: origin
        )
    }

    private var offer: AlertState<LoginCertificateFeature.Action.ServerTrust> {
        AlertState {
            TextState(L10n.Login.trustCertificateTitle)
        } actions: {
            ButtonState(action: .trustButtonTapped(certificate)) {
                TextState(L10n.Login.trustCertificateButton)
            }
            ButtonState(role: .cancel) {
                TextState(L10n.Common.cancel)
            }
        } message: {
            TextState(L10n.Login.trustCertificateMessage(certificate.subject, certificate.fingerprintLines))
        }
    }

    private func makeCertificateStore(
        trustServer: @escaping @Sendable (PresentedCertificate) async throws -> Void
    ) -> TestStoreOf<LoginCertificateFeature> {
        TestStore(initialState: LoginCertificateFeature.State()) {
            LoginCertificateFeature()
        } withDependencies: {
            $0.clientCertificateClient.trustServer = trustServer
        }
    }

    @Test("An offered certificate is shown with its fingerprint, and trusting it saves the key and tells the form")
    func trustingSavesAndDelegates() async {
        let saved = LockIsolated<[PresentedCertificate]>([])
        let store = makeCertificateStore { certificate in saved.withValue { $0.append(certificate) } }

        await store.send(.serverCertificateOffered(certificate)) { $0.destination = .serverTrust(offer) }
        await store
            .send(.destination(.presented(.serverTrust(.trustButtonTapped(certificate))))) { $0.destination = nil }
        await store.receive(\.serverTrustSaved)
        await store.receive(.delegate(.serverTrusted))
        #expect(saved.value == [certificate])
    }

    @Test("A key that could not be saved is reported, never trusted silently")
    func saveFailureIsReported() async {
        let store = makeCertificateStore { _ in throw AuthClientError.keychain("full") }

        await store.send(.serverCertificateOffered(certificate)) { $0.destination = .serverTrust(offer) }
        await store
            .send(.destination(.presented(.serverTrust(.trustButtonTapped(certificate))))) { $0.destination = nil }
        await store.receive(\.serverTrustSaved)
        await store.receive(.delegate(.serverTrustFailed))
    }

    @Test("Dismissing the offer saves nothing")
    func dismissingSavesNothing() async {
        let store = makeCertificateStore { _ in Issue.record("nothing may be trusted") }

        await store.send(.serverCertificateOffered(certificate)) { $0.destination = .serverTrust(offer) }
        await store.send(.destination(.dismiss)) { $0.destination = nil }
    }

    @Test("A failed connection test on an untrusted certificate offers it, and trusting it tests again")
    func formOffersAndRetries() async {
        let clock = TestClock()
        let offered = certificate
        let calls = LockIsolated(0)
        let store = makeStore(
            LoginFormFeature.State(host: TestHost.serverWithPort),
            clock: clock,
            fetchStatus: { [passwordOnly] _ in
                if calls.withValue({ $0 += 1; return $0 }) == 1 {
                    throw AuthClientError.untrustedServerCertificate(offered)
                }
                return passwordOnly
            }
        )

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.failure) {
            $0.connectionPhase = .failure
            $0.errorMessage = L10n.Login.errorServerCertificateNotTrusted
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.receive(\.certificate.serverCertificateOffered) { $0.certificate.destination = .serverTrust(offer) }
        await LoginFormTestSupport.revealError(
            store,
            clock: clock,
            message: L10n.Login.errorServerCertificateNotTrusted
        )
        await clock.advance(by: .seconds(1))
        await store.receive(\.revertToIdle) { $0.connectionPhase = .idle }

        await store.send(.certificate(.delegate(.serverTrusted)))
        await retestAfterTrust(store, clock: clock)
    }

    @Test("An untrusted certificate found while the certificate sheet is open does not ask over it")
    func openSheetHoldsBackTheOffer() async {
        let clock = TestClock()
        let offered = certificate
        let store = makeStore(
            LoginFormFeature.State(
                host: TestHost.serverWithPort,
                certificate: .init(prompt: .init(origin: origin, kind: .missing))
            ),
            clock: clock,
            fetchStatus: { _ in throw AuthClientError.untrustedServerCertificate(offered) }
        )

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await store.send(.certificate(.buttonTapped)) {
            $0.certificate.destination = .sheet(ClientCertificateFeature.State(origin: origin))
        }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.failure) {
            $0.connectionPhase = .failure
            $0.errorMessage = L10n.Login.errorServerCertificateNotTrusted
            $0.certificate.prompt = nil
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.receive(\.certificate.serverCertificateOffered)
        await LoginFormTestSupport.revealError(
            store,
            clock: clock,
            message: L10n.Login.errorServerCertificateNotTrusted
        )
        await clock.advance(by: .seconds(1))
        await store.receive(\.revertToIdle) { $0.connectionPhase = .idle }
    }

    private func retestAfterTrust(
        _ store: TestStore<LoginFormFeature.State, LoginFormFeature.Action>,
        clock: TestClock<Duration>
    ) async {
        await store.receive(\.testConnectionButtonTapped) {
            $0.connectionPhase = .testing
            $0.errorMessage = nil
            $0.errorReveal = .hidden
        }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.success) {
            $0.connectionPhase = .success
            $0.authStatus = passwordOnly
        }
        await store.receive(\.certificate.lookUpRequested)
        await finishSuccessBeat(store, clock: clock)
    }

    @Test("A server whose key changed says so and offers nothing")
    func changedKeyOffersNothing() async {
        let clock = TestClock()
        let store = makeStore(
            LoginFormFeature.State(host: TestHost.serverWithPort),
            clock: clock,
            fetchStatus: { _ in throw AuthClientError.serverCertificateChanged }
        )

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.failure) {
            $0.connectionPhase = .failure
            $0.errorMessage = L10n.Login.errorServerCertificateChanged
        }
        await store.receive(\.certificate.lookUpRequested)
        await LoginFormTestSupport.revealError(store, clock: clock, message: L10n.Login.errorServerCertificateChanged)
        await clock.advance(by: .seconds(1))
        await store.receive(\.revertToIdle) { $0.connectionPhase = .idle }
    }

    @Test("A key that could not be saved shows the keychain message")
    func formReportsASaveFailure() async {
        let clock = TestClock()
        let store = makeStore(LoginFormFeature.State(host: TestHost.serverWithPort), clock: clock)

        await store.send(.certificate(.delegate(.serverTrustFailed))) { $0.errorMessage = L10n.Login.errorKeychain }
        await LoginFormTestSupport.revealError(store, clock: clock, message: L10n.Login.errorKeychain)
    }
}
