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
protocol LoginClientCertificateSupport {}

extension LoginClientCertificateSupport {
    var origin: ClientCertificateOrigin {
        ClientCertificateOrigin(host: TestHost.server, port: 8443)
    }

    var summary: ClientCertificateSummary {
        ClientCertificateSummary(subject: TestCertificate.subject)
    }

    var passwordOnly: AuthStatus {
        AuthStatus(localEnabled: true, oidcEnabled: false)
    }

    func makeStore(
        _ state: LoginFormFeature.State,
        clock: TestClock<Duration>,
        certificates: [ClientCertificateOrigin: ClientCertificateSummary] = [:],
        fetchStatus: @escaping @Sendable (URL) async throws -> AuthStatus = { _ in
            throw AuthClientError.network("unused")
        }
    ) -> TestStore<LoginFormFeature.State, LoginFormFeature.Action> {
        TestStore(initialState: state) {
            LoginFormFeature()
        } withDependencies: {
            $0.authClient.fetchStatus = fetchStatus
            $0.continuousClock = clock
            $0.clientCertificateClient = .inMemory(certificates)
        }
    }

    func finishSuccessBeat(
        _ store: TestStore<LoginFormFeature.State, LoginFormFeature.Action>,
        clock: TestClock<Duration>
    ) async {
        await clock.advance(by: .seconds(0.5))
        await store.receive(\.advanceToCredentials) { $0.currentPage = .credentials }
    }
}
