import CoreModels
import Foundation
import Keychain
@testable import NetworkClient
import Testing
import TestUtils

extension Trait where Self == ConditionTrait {
    static var localTLSOnly: Self {
        .disabled(if: ProcessInfo.processInfo.environment["CI"] != nil, "A real TLS handshake times out on CI runners")
    }
}

@Suite("Client certificates (mTLS)", .serialized)
struct ClientCertificateTests {
    private func makeClient(store: ClientIdentityStore) throws -> NetworkClient {
        let anchor = try MutualTLSFixtures.certificateAuthority()
        return NetworkClient.live(
            trustEvaluator: DevCATrustEvaluator(anchor: anchor),
            certificates: ClientCertificateChallengeHandler(store: store),
            cookieStorage: HTTPCookieStorage()
        )
    }

    private func install(_ file: NetworkClientFixture, in store: ClientIdentityStore, for url: URL) throws {
        let origin = try #require(ClientCertificateOrigin(url: url))
        try store.install(
            pkcs12: MutualTLSFixtures.data(file),
            passphrase: MutualTLSFixtures.passphrase,
            for: origin
        )
    }

    private func request(_ client: NetworkClient, _ baseURL: URL) async throws -> (Data, HTTPURLResponse) {
        try await client.send(URLRequest(url: baseURL.appending(path: "api/auth/status")))
    }

    @Test(
        "A valid certificate gets through the handshake",
        .localTLSOnly,
        arguments: [NetworkClientFixture.clientIdentity, .clientLegacyIdentity]
    )
    func validCertificate(fixture: NetworkClientFixture) async throws {
        let server = try MutualTLSTestServer()
        let baseURL = try await server.start()
        defer { server.stop() }
        let store = ClientIdentityStore(keychain: .inMemory())
        try install(fixture, in: store, for: baseURL)

        let (data, response) = try await request(makeClient(store: store), baseURL)

        #expect(response.statusCode == 200)
        #expect(String(decoding: data, as: UTF8.self) == "ok")
    }

    @Test("No certificate is reported as required, never as offline", .localTLSOnly)
    func missingCertificate() async throws {
        let server = try MutualTLSTestServer()
        let baseURL = try await server.start()
        defer { server.stop() }
        let client = try makeClient(store: ClientIdentityStore(keychain: .inMemory()))

        await #expect(throws: NetworkError.clientCertificateRequired) {
            try await request(client, baseURL)
        }
    }

    @Test("A certificate from an untrusted issuer is reported as rejected", .localTLSOnly)
    func rejectedCertificate() async throws {
        let server = try MutualTLSTestServer()
        let baseURL = try await server.start()
        defer { server.stop() }
        let store = ClientIdentityStore(keychain: .inMemory())
        try install(.rogueClientIdentity, in: store, for: baseURL)

        await #expect(throws: NetworkError.clientCertificateRejected) {
            try await request(makeClient(store: store), baseURL)
        }
    }

    @Test("nginx's own 400 pages are recognized")
    func nginxPages() {
        let handler = ClientCertificateChallengeHandler(store: ClientIdentityStore(keychain: .inMemory()))
        let url = URL(string: "\(TestHost.exampleURLString)/")!
        let missing = Data("<html><head><title>400 No required SSL certificate was sent</title>".utf8)
        let refused = Data("<html><head><title>400 The SSL certificate error</title>".utf8)
        #expect(handler.certificateError(status: 400, bodyPrefix: missing, url: url) == .clientCertificateRequired)
        #expect(handler.certificateError(status: 400, bodyPrefix: refused, url: url) == .clientCertificateRejected)
    }

    @Test("nginx: an untrusted certificate's 400 page reads as rejected, a valid one gets through", .localTLSOnly)
    func nginxRejectedAndValid() async throws {
        let server = try MutualTLSTestServer(mode: .nginxErrorPage)
        let baseURL = try await server.start()
        defer { server.stop() }
        let rogueStore = ClientIdentityStore(keychain: .inMemory())
        try install(.rogueClientIdentity, in: rogueStore, for: baseURL)
        await #expect(throws: NetworkError.clientCertificateRejected) {
            try await request(makeClient(store: rogueStore), baseURL)
        }

        let store = ClientIdentityStore(keychain: .inMemory())
        try install(.clientIdentity, in: store, for: baseURL)
        let (_, response) = try await request(makeClient(store: store), baseURL)
        #expect(response.statusCode == 200)
    }

    @Test("nginx: replacing a refused certificate is used on the very next request", .localTLSOnly)
    func nginxReplacedCertificateSameClient() async throws {
        let server = try MutualTLSTestServer(mode: .nginxErrorPage, keepsConnectionsOpen: true)
        let baseURL = try await server.start()
        defer { server.stop() }
        let store = ClientIdentityStore(keychain: .inMemory())
        let client = try makeClient(store: store)
        try install(.rogueClientIdentity, in: store, for: baseURL)
        await #expect(throws: NetworkError.clientCertificateRejected) {
            try await request(client, baseURL)
        }

        try install(.clientIdentity, in: store, for: baseURL)
        let (_, response) = try await request(client, baseURL)
        #expect(response.statusCode == 200)
    }

    @Test("A removed certificate is not presented again while other servers keep theirs", .localTLSOnly)
    func removedCertificateNotReused() async throws {
        let server = try MutualTLSTestServer(mode: .nginxErrorPage, keepsConnectionsOpen: true)
        let baseURL = try await server.start()
        defer { server.stop() }
        let store = ClientIdentityStore(keychain: .inMemory())
        let client = try makeClient(store: store)
        try install(.clientIdentity, in: store, for: baseURL)
        let otherURL = try #require(URL(string: "https://other.example:8443"))
        try install(.clientIdentity, in: store, for: otherURL)
        let (_, first) = try await request(client, baseURL)
        #expect(first.statusCode == 200)

        try store.remove(for: #require(ClientCertificateOrigin(url: baseURL)))
        await #expect(throws: NetworkError.clientCertificateRequired) {
            try await request(client, baseURL)
        }
        #expect(store.hasCertificate(for: otherURL))
    }

    @Test("A real 400 from the server is never taken for a certificate refusal")
    func ordinary400() throws {
        let handler = ClientCertificateChallengeHandler(store: ClientIdentityStore(keychain: .inMemory()))
        let url = URL(string: "\(TestHost.exampleURLString)/api/files")!
        _ = handler.handle(ClientCertificateChallengeFixture.make(host: TestHost.example, port: 443))
        let json = try NetworkClientFixture.responseErrorNameRequired.data()
        #expect(handler.certificateError(status: 400, bodyPrefix: json, url: url) == nil)
        #expect(handler.certificateError(status: 200, bodyPrefix: Data("ssl certificate error".utf8), url: url) == nil)
    }

    @Test("Downloads present the certificate too", .localTLSOnly)
    func downloadPresentsCertificate() async throws {
        let server = try MutualTLSTestServer()
        let baseURL = try await server.start()
        defer { server.stop() }
        let store = ClientIdentityStore(keychain: .inMemory())
        try install(.clientIdentity, in: store, for: baseURL)

        let (fileURL, response) = try await makeClient(store: store).download(URLRequest(url: baseURL))
        defer { try? FileManager.default.removeItem(at: fileURL) }

        #expect(response.statusCode == 200)
        #expect(try String(contentsOf: fileURL, encoding: .utf8) == "ok")
    }
}
