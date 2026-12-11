import CoreModels
import Foundation
import Keychain
@testable import NetworkClient
import Testing
import TestUtils

@Suite("ClientCertificateClient")
struct ClientCertificateClientTests {
    private let first = ClientCertificateOrigin(host: TestHost.firstServer, port: 443)
    private let second = ClientCertificateOrigin(host: TestHost.secondServer, port: 8443)

    @Test("the live client installs, reads, removes and clears through the identity store")
    func liveClientUsesTheStore() async throws {
        let store = ClientIdentityStore(keychain: .inMemory())
        let client = ClientCertificateClient.live(store: store)

        let summary = try await client.install(
            MutualTLSFixtures.data(.clientIdentity),
            MutualTLSFixtures.passphrase,
            first
        )
        _ = try await client.install(MutualTLSFixtures.data(.clientIdentity), MutualTLSFixtures.passphrase, second)

        #expect(summary.subject == TestCertificate.subject)
        #expect(await client.summary(first) == summary)
        #expect(store.summary(for: first) == summary)

        await client.remove(first)
        #expect(store.summary(for: first) == nil)
        #expect(store.summary(for: second) != nil)

        await client.removeAll([])
        #expect(store.summary(for: second) == nil)
    }

    @Test("the live client reports a wrong passphrase as the import error and stores nothing")
    func liveClientInstallFailure() async {
        let store = ClientIdentityStore(keychain: .inMemory())
        let client = ClientCertificateClient.live(store: store)

        await #expect(throws: ClientCertificateImportError.wrongPassword) {
            _ = try await client.install(MutualTLSFixtures.data(.clientIdentity), TestAccount.rejectedPassword, first)
        }
        #expect(store.summary(for: first) == nil)
    }

    @Test("hasCertificate follows the URL's origin including its port and rejects a URL without a host")
    func hasCertificateByURL() throws {
        let store = ClientIdentityStore(keychain: .inMemory())
        try store.install(
            pkcs12: MutualTLSFixtures.data(.clientIdentity),
            passphrase: MutualTLSFixtures.passphrase,
            for: second
        )

        #expect(store.hasCertificate(for: URL(filePath: "/")) == false)
        #expect(try store.hasCertificate(for: #require(URL(string: "https://\(TestHost.secondServer):8443/api"))))
        #expect(try !store.hasCertificate(for: #require(URL(string: "https://\(TestHost.secondServer)"))))
        #expect(try !store.hasCertificate(for: #require(URL(string: "https://\(TestHost.firstServer):8443"))))
    }
}
