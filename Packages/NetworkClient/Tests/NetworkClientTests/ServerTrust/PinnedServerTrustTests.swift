import CoreModels
import Foundation
import Keychain
@testable import NetworkClient
import Synchronization
import Testing
import TestUtils

private final class AdjustableNow: Sendable {
    private let value = Mutex(MockDate.date)

    var now: Date {
        value.withLock { $0 }
    }

    func advance(by seconds: TimeInterval) {
        value.withLock { $0.addTimeInterval(seconds) }
    }
}

struct PinnedServerTrustTests {
    @Test("The fingerprint is shown in even lines and loses nothing")
    func fingerprintLines() throws {
        let certificate = try presented(SelfSignedCertificates.other)
        let lines = certificate.fingerprintLines.split(separator: "\n")
        #expect(lines.map { $0.split(separator: ":").count } == [8, 8, 8, 8])
        #expect(lines.joined(separator: ":") == certificate.fingerprint)
    }

    private let origin = ClientCertificateOrigin(host: TestHost.nasLocal, port: 8443)
    private let url = URL(string: "https://nas.local:8443/api/features")!
    private let clock = AdjustableNow()

    private func makeStore() -> TrustedServerStore {
        let clock = clock
        return TrustedServerStore(keychain: .inMemory(), now: { clock.now })
    }

    private func presented(_ base64: String) throws -> PresentedCertificate {
        try #require(PresentedCertificate(trust: SelfSignedCertificates.trust(base64), origin: origin))
    }

    private func decision(_ store: TrustedServerStore, _ base64: String) -> URLSession.AuthChallengeDisposition {
        PinnedServerTrustEvaluator(store: store).decide(trust: SelfSignedCertificates.trust(base64), origin: origin).0
    }

    @Test("A certificate nobody trusted is refused and offered, with the fingerprint a person can compare")
    func untrustedCertificateIsOffered() throws {
        let store = makeStore()
        #expect(decision(store, SelfSignedCertificates.first) == .performDefaultHandling)
        let failure = try #require(store.recentFailure(for: url))
        #expect(try failure == .untrusted(presented(SelfSignedCertificates.first)))
        #expect(failure.certificate.subject == TestHost.nasLocal)
        #expect(failure.certificate.fingerprint.split(separator: ":").count == 32)
    }

    @Test("Once trusted, the same certificate and a renewal on the same key are accepted")
    func trustedKeyIsAcceptedThroughARenewal() throws {
        let store = makeStore()
        try store.trust(presented(SelfSignedCertificates.first))
        #expect(decision(store, SelfSignedCertificates.first) == .useCredential)
        #expect(decision(store, SelfSignedCertificates.renewed) == .useCredential)
        #expect(store.recentFailure(for: url) == nil)
    }

    @Test("Another key than the trusted one is refused and named as a change")
    func changedKeyIsRefused() throws {
        let store = makeStore()
        try store.trust(presented(SelfSignedCertificates.first))
        #expect(decision(store, SelfSignedCertificates.other) == .performDefaultHandling)
        #expect(try store.recentFailure(for: url) == .changed(presented(SelfSignedCertificates.other)))
    }

    @Test("A trusted key is only trusted for its own host and port")
    func trustStaysWithItsOrigin() throws {
        let store = makeStore()
        try store.trust(presented(SelfSignedCertificates.first))
        let elsewhere = ClientCertificateOrigin(host: TestHost.nasLocal, port: 9443)
        let disposition = PinnedServerTrustEvaluator(store: store)
            .decide(trust: SelfSignedCertificates.trust(SelfSignedCertificates.first), origin: elsewhere).0
        #expect(disposition == .performDefaultHandling)
    }

    @Test("A refusal is only blamed for the request that just failed")
    func failureExpires() {
        let store = makeStore()
        _ = decision(store, SelfSignedCertificates.first)
        #expect(store.recentFailure(for: url) != nil)
        clock.advance(by: 11)
        #expect(store.recentFailure(for: url) == nil)
    }

    @Test("The failed request reports the certificate, or the change, instead of a bare TLS error")
    func errorCarriesTheCertificate() throws {
        let store = makeStore()
        let untrusted = URLError(.serverCertificateUntrusted, userInfo: [NSURLErrorFailingURLErrorKey: url])
        #expect(NetworkError
            .from(untrusted, url: url, trustedServers: store) == .transport(untrusted.localizedDescription))

        _ = decision(store, SelfSignedCertificates.first)
        #expect(try NetworkError.from(untrusted, url: url, trustedServers: store)
            == .untrustedServerCertificate(presented(SelfSignedCertificates.first)))

        try store.trust(presented(SelfSignedCertificates.first))
        _ = decision(store, SelfSignedCertificates.other)
        #expect(try NetworkError.from(untrusted, url: url, trustedServers: store)
            == .serverCertificateChanged(presented(SelfSignedCertificates.other)))
    }

    @Test("A sign out forgets every trusted server except the ones kept, and an empty set forgets all")
    func forgettingKeepsOnlyTheNamedServers() throws {
        let store = makeStore()
        let certificate = try presented(SelfSignedCertificates.first)
        try store.trust(certificate)

        try store.forget(except: [origin])
        #expect(decision(store, SelfSignedCertificates.first) == .useCredential)

        try store.forget(except: [])
        #expect(decision(store, SelfSignedCertificates.first) == .performDefaultHandling)
    }

    @Test("Servers trusted at the same time are all forgotten at sign out")
    func concurrentTrustsKeepTheIndexWhole() throws {
        let store = makeStore()
        let origins = (1 ... 200).map { ClientCertificateOrigin(host: TestHost.server, port: $0) }

        DispatchQueue.concurrentPerform(iterations: origins.count) { index in
            try? store.trust(PresentedCertificate(
                subject: TestHost.server, certificateData: Data(), publicKey: Data(), origin: origins[index]
            ))
        }
        #expect(origins.allSatisfy(store.hasPin))
        try store.forget(except: [])

        #expect(origins.filter { store.hasPin(for: $0) }.isEmpty)
    }

    @Test(
        "A real handshake with a server the system does not trust: refused, offered, then reachable once trusted",
        .localTLSOnly
    )
    func realHandshake() async throws {
        let server = try MutualTLSTestServer(mode: .serverOnly)
        let baseURL = try await server.start()
        defer { server.stop() }
        let trusted = TrustedServerStore(keychain: .inMemory())
        let client = NetworkClient.live(
            trustedServers: trusted,
            certificates: ClientCertificateChallengeHandler(store: ClientIdentityStore(keychain: .inMemory())),
            cookieStorage: HTTPCookieStorage()
        )
        let request = URLRequest(url: baseURL.appending(path: "api/auth/status"))

        var offered: PresentedCertificate?
        do {
            _ = try await client.send(request)
        } catch let NetworkError.untrustedServerCertificate(certificate) {
            offered = certificate
        }
        let certificate = try #require(offered)
        #expect(certificate.origin == ClientCertificateOrigin(url: baseURL))

        try trusted.trust(certificate)
        let (data, response) = try await client.send(request)
        #expect(response.statusCode == 200)
        #expect(String(decoding: data, as: UTF8.self) == "ok")
    }
}
