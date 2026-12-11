import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import NetworkClient
import Testing
import TestUtils

@MainActor
@Suite("LoginFormFeature server branding", .isolatedDependencies)
struct LoginBrandingTests {
    private typealias Store = TestStore<LoginFormFeature.State, LoginFormFeature.Action>

    private let status = AuthStatus(localEnabled: true, oidcEnabled: true)
    private let custom = Branding(appName: "Family Cloud", appLogoUrl: "/static/logo/custom.png")

    private let logoBytes = Data([0x89, 0x50, 0x4E, 0x47])

    private func logoResponse(statusCode: Int) -> @Sendable (URL) async throws -> Data {
        { [logoBytes] _ in
            guard HTTPStatus.success ~= statusCode else { throw AuthClientError.server(statusCode: statusCode) }
            return logoBytes
        }
    }

    private func makeStore(
        clock: TestClock<Duration>,
        logoStatusCode: Int = 200,
        fetchBranding: @escaping @Sendable (URL) async throws -> Branding
    ) -> Store {
        TestStore(initialState: LoginFormFeature.State(connectionPhase: .testing, host: TestHost.server)) {
            LoginFormFeature()
        } withDependencies: {
            $0.authClient.fetchBranding = fetchBranding
            $0.authClient.fetchLogo = logoResponse(statusCode: logoStatusCode)
            $0.continuousClock = clock
            $0.clientCertificateClient = .inMemory([:])
        }
    }

    @Test("A renamed server's branding is kept after a successful connection test, and Back drops it")
    func customBrandingLoadsAndBackClearsIt() async {
        let clock = TestClock()
        let store = makeStore(clock: clock, fetchBranding: { [custom] _ in custom })

        await store.send(.testConnectionResponse(.success(status))) {
            $0.authStatus = status
            $0.connectionPhase = .success
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.receive(\.brandingLoaded) { $0.branding = custom }
        await store.receive(\.logoLoaded) { $0.logoImageData = logoBytes }
        await clock.advance(by: .seconds(0.5))
        await store.receive(\.advanceToCredentials) { $0.currentPage = .credentials }

        await store.send(.backButtonTapped) {
            $0.currentPage = .server
            $0.connectionPhase = .idle
            $0.authStatus = nil
            $0.branding = nil
            $0.logoImageData = nil
        }
        await store.receive(\.certificate.lookUpRequested)
    }

    @Test("A logo the server refuses to serve leaves the monogram: no image data is kept")
    func refusedLogoIsNotKept() async {
        let clock = TestClock()
        let store = makeStore(clock: clock, logoStatusCode: 404, fetchBranding: { [custom] _ in custom })

        await store.send(.testConnectionResponse(.success(status))) {
            $0.authStatus = status
            $0.connectionPhase = .success
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.receive(\.brandingLoaded) { $0.branding = custom }
        await clock.advance(by: .seconds(0.5))
        await store.receive(\.advanceToCredentials) { $0.currentPage = .credentials }
        await store.finish()
    }

    @Test("Stock branding or a failed fetch leaves the plain Log In title")
    func stockOrFailedBrandingIsIgnored() async {
        for fetch in [
            { @Sendable (_: URL) async throws -> Branding in Branding() },
            { @Sendable (_: URL) async throws -> Branding in throw AuthClientError.network(TestFailure.offline) },
        ] {
            let clock = TestClock()
            let store = makeStore(clock: clock, fetchBranding: fetch)
            await store.send(.testConnectionResponse(.success(status))) {
                $0.authStatus = status
                $0.connectionPhase = .success
            }
            await store.receive(\.certificate.lookUpRequested)
            await clock.advance(by: .seconds(0.5))
            await store.receive(\.advanceToCredentials) { $0.currentPage = .credentials }
        }
    }
}
