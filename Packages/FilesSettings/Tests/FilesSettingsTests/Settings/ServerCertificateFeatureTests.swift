import ComposableArchitecture
import CoreModels
@testable import DesignSystem
@testable import FilesSettings
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

@Suite("Server certificate", .isolatedDependencies)
@MainActor
struct ServerCertificateFeatureTests {
    private nonisolated static let certificate = PresentedCertificate(
        subject: TestHost.server,
        certificateData: Data("certificate".utf8),
        publicKey: Data("key".utf8),
        origin: ClientCertificateOrigin(host: TestHost.server, port: 443)
    )

    private func store(
        _ phase: ServerCertificateFeature.Phase = .idle,
        review: ServerCertificateReview = .trusted,
        trust: @escaping @Sendable (PresentedCertificate) async throws -> Void = { _ in }
    ) -> TestStoreOf<ServerCertificateFeature> {
        TestStore(initialState: .init(serverURL: TestHost.serverURL, phase: phase)) {
            ServerCertificateFeature()
        } withDependencies: {
            $0.clientCertificateClient.inspectServer = { _ in review }
            $0.clientCertificateClient.trustServer = trust
        }
    }

    @Test("A check shows what the server presents, and asks only when it is not trusted", arguments: [
        (ServerCertificateReview.trusted, ServerCertificateFeature.Phase.trusted, false),
        (.untrusted(certificate), .untrusted(certificate), true),
        (.changed(certificate), .changed(certificate), true),
        (.unreachable, .unreachable, false),
    ])
    func check(
        review: ServerCertificateReview,
        phase: ServerCertificateFeature.Phase,
        asks: Bool
    ) async {
        let store = store(review: review)

        await store.send(.checkButtonTapped) { $0.phase = .checking }
        await store.receive(.reviewed(review)) { $0.phase = phase }
        #expect((store.state.phase.offered != nil) == asks)
    }

    @Test("A second tap while checking does nothing")
    func checkOnce() async {
        await store(.checking).send(.checkButtonTapped)
    }

    @Test("Trusting saves the certificate that was shown", arguments: [
        ServerCertificateFeature.Phase.untrusted(certificate),
        .changed(certificate),
    ])
    func trust(phase: ServerCertificateFeature.Phase) async {
        let saved = LockIsolated<[PresentedCertificate]>([])
        let store = store(phase) { certificate in saved.withValue { $0.append(certificate) } }

        await store.send(.trustButtonTapped) { $0.phase = .checking }
        await store.receive(.trustSaved(true)) { $0.phase = .trusted }
        #expect(saved.value == [Self.certificate])
    }

    @Test("A certificate that cannot be saved is not shown as trusted")
    func trustFails() async {
        let store = store(.untrusted(Self.certificate)) { _ in throw URLError(.cannotWriteToFile) }

        await store.send(.trustButtonTapped) { $0.phase = .checking }
        await store.receive(.trustSaved(false)) { $0.phase = .notSaved }
    }

    @Test("Trust with nothing on offer saves nothing")
    func trustNothing() async {
        await store(.trusted) { _ in Issue.record("nothing was offered") }.send(.trustButtonTapped)
    }

    @Test("Cancel leaves the server untrusted, and closing after an answer keeps the answer")
    func dismiss() async {
        let asking = store(.changed(Self.certificate))
        await asking.send(.dismissed) { $0.phase = .idle }

        await store(.checking).send(.dismissed)
    }

    @Test("Only a server on https has a certificate", arguments: [("https", true), ("http", false)])
    func availability(scheme: String, isAvailable: Bool) throws {
        let url = try #require(URL(string: "\(scheme)://\(TestHost.server)"))
        #expect(ServerCertificateFeature.State(serverURL: url).isAvailable == isAvailable)
    }

    @Test("A replaced certificate gets the stronger question")
    func question() {
        let first = ServerCertificateFeature.Phase.untrusted(Self.certificate).question(onTrust: {}, onDismiss: {})
        let changed = ServerCertificateFeature.Phase.changed(Self.certificate).question(onTrust: {}, onDismiss: {})
        #expect(first.title == L10n.Login.trustCertificateTitle)
        #expect(first.role == .standard)
        #expect(changed.title == L10n.ServerCertificate.changedTitle)
        #expect(changed.role == .destructive)
    }

    @Test("The Server page drives the check through its child")
    func throughServerInfo() async {
        let store = TestStore(initialState: ServerInfoFeature.State(serverURL: TestHost.serverURL)) {
            ServerInfoFeature()
        } withDependencies: {
            $0.clientCertificateClient.inspectServer = { _ in .trusted }
        }

        await store.send(.certificate(.checkButtonTapped)) { $0.certificate.phase = .checking }
        await store.receive(.certificate(.reviewed(.trusted))) { $0.certificate.phase = .trusted }
    }
}
