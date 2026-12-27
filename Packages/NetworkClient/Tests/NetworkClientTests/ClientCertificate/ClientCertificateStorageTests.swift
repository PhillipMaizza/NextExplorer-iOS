import CoreModels
import Foundation
import Keychain
@testable import NetworkClient
import Synchronization
import Testing
import TestUtils

@Suite("Client certificate storage and attribution", .serialized)
struct ClientCertificateStorageTests {
    @Test("A wrong password and a junk file are told apart")
    func importErrors() {
        let store = ClientIdentityStore(keychain: .inMemory())
        let origin = ClientCertificateOrigin(host: "localhost", port: 443)

        #expect(throws: ClientCertificateImportError.wrongPassword) {
            try store.install(
                pkcs12: MutualTLSFixtures.data(.clientIdentity),
                passphrase: TestAccount.rejectedPassword,
                for: origin
            )
        }
        #expect(throws: ClientCertificateImportError.invalidFile) {
            try store.install(pkcs12: Data("not a certificate".utf8), passphrase: "", for: origin)
        }
        #expect(store.summary(for: origin) == nil)
    }

    @Test("An installed certificate survives a relaunch and can be removed")
    func persistence() throws {
        let keychain = KeychainClient.inMemory()
        let origin = ClientCertificateOrigin(host: "Files.Example.com", port: 8443)
        let summary = try ClientIdentityStore(keychain: keychain).install(
            pkcs12: MutualTLSFixtures.data(.clientIdentity),
            passphrase: MutualTLSFixtures.passphrase,
            for: origin
        )
        #expect(summary.subject == TestCertificate.subject)
        #expect(summary.issuer == "NextExplorer mTLS Dev CA")
        #expect(summary.expiresAt != nil)

        let relaunched = ClientIdentityStore(keychain: keychain)
        #expect(relaunched.summary(for: ClientCertificateOrigin(host: TestHost.server, port: 8443)) == summary)
        #expect(relaunched.credential(for: origin) != nil)
        #expect(relaunched.summary(for: ClientCertificateOrigin(host: TestHost.server, port: 443)) == nil)

        relaunched.remove(for: origin)
        #expect(relaunched.summary(for: origin) == nil)
        #expect(ClientIdentityStore(keychain: keychain).summary(for: origin) == nil)
    }

    @Test("Signing out removes every certificate except those for servers still signed in")
    func removeAllExcept() throws {
        let keychain = KeychainClient.inMemory()
        let store = ClientIdentityStore(keychain: keychain)
        let kept = ClientCertificateOrigin(host: TestHost.firstServer, port: 443)
        let dropped = ClientCertificateOrigin(host: TestHost.secondServer, port: 8443)
        for origin in [kept, dropped] {
            try store.install(
                pkcs12: MutualTLSFixtures.data(.clientIdentity),
                passphrase: MutualTLSFixtures.passphrase,
                for: origin
            )
        }
        #expect(ClientIdentityStore(keychain: keychain).installedOrigins() == [kept, dropped])

        store.removeAll(except: [kept])
        #expect(store.summary(for: dropped) == nil)
        #expect(store.summary(for: kept) != nil)

        store.removeAll(except: [])
        let relaunched = ClientIdentityStore(keychain: keychain)
        #expect(relaunched.installedOrigins().isEmpty)
        #expect(relaunched.summary(for: kept) == nil)
        #expect(try keychain.load(kept.keychainKey) == nil)
    }

    enum Overlap: CaseIterable {
        case failedInstall, removal
    }

    @Test("A certificate installed while another call for its server runs stays listed", arguments: Overlap.allCases)
    func anInstallBesideAnotherCallStaysListed(overlap: Overlap) throws {
        let origin = ClientCertificateOrigin(host: TestHost.server, port: 443)
        let stored = KeychainClient.inMemory()
        let duringCall = Mutex<(@Sendable () -> Void)?>(nil)
        let keychain = KeychainClient(
            save: { key, data in
                if overlap == .failedInstall, key == origin.keychainKey, let work = duringCall.withLock({ $0.take() }) {
                    work()
                    throw KeychainError.unexpectedStatus(errSecInteractionNotAllowed)
                }
                try stored.save(key, data)
            },
            load: stored.load,
            delete: { key in
                try stored.delete(key)
                if key == origin.keychainKey {
                    duringCall.withLock { $0.take() }?()
                }
            }
        )
        let store = ClientIdentityStore(keychain: keychain)
        let install: @Sendable () -> Void = {
            _ = try? store.install(
                pkcs12: MutualTLSFixtures.data(.clientIdentity),
                passphrase: MutualTLSFixtures.passphrase,
                for: origin
            )
        }
        duringCall.withLock { $0 = install }

        switch overlap {
        case .failedInstall: install()
        case .removal: store.remove(for: origin)
        }

        #expect(try stored.load(origin.keychainKey) != nil)
        #expect(ClientIdentityStore(keychain: stored).installedOrigins() == [origin])
    }

    @Test("A dropped connection is only blamed on the certificate right after a challenge")
    func attribution() {
        let clock = MutableClock()
        let handler = ClientCertificateChallengeHandler(
            store: ClientIdentityStore(keychain: .inMemory()),
            now: { clock.now }
        )
        let url = URL(string: NetworkClientTestValue.browseURLString)!
        let dropped = URLError(.networkConnectionLost)

        #expect(NetworkError.from(dropped, url: url, certificates: handler) == .offline)

        _ = handler.handle(ClientCertificateChallengeFixture.make(host: TestHost.example, port: 443))
        #expect(NetworkError.from(dropped, url: url, certificates: handler) == .clientCertificateRequired)
        #expect(NetworkError.from(URLError(.notConnectedToInternet), url: url, certificates: handler) == .offline)
        #expect(NetworkError
            .from(dropped, url: URL(string: TestHost.otherServerURLString)!, certificates: handler) == .offline)

        clock.advance(by: 60)
        #expect(NetworkError.from(dropped, url: url, certificates: handler) == .offline)

        _ = handler.handle(ClientCertificateChallengeFixture.make(host: TestHost.example, port: 443))
        handler.recordResponse(for: url)
        #expect(NetworkError.from(dropped, url: url, certificates: handler) == .offline)

        _ = handler.handle(ClientCertificateChallengeFixture.make(host: TestHost.example, port: 443))
        #expect(NetworkError.from(dropped, url: url, certificates: handler) == .offline)
    }

    @Test("A certificate change makes a refused handshake count again")
    func verificationResetsOnChange() throws {
        let store = ClientIdentityStore(keychain: .inMemory())
        let handler = ClientCertificateChallengeHandler(store: store)
        let url = URL(string: Constants.apiBaseURLString)!
        _ = handler.handle(ClientCertificateChallengeFixture.make(host: TestHost.example, port: 443))
        handler.recordResponse(for: url)

        let origin = ClientCertificateOrigin(host: TestHost.example, port: 443)
        try store.install(
            pkcs12: MutualTLSFixtures.data(.clientIdentity),
            passphrase: MutualTLSFixtures.passphrase,
            for: origin
        )
        _ = handler.handle(ClientCertificateChallengeFixture.make(host: TestHost.example, port: 443))
        #expect(NetworkError
            .from(URLError(.networkConnectionLost), url: url, certificates: handler) == .clientCertificateRejected)
    }

    @Test("A certificate that expired mid session is blamed when the next handshake fails")
    func expiredCertificateCountsOnVerifiedOrigin() throws {
        let clock = MutableClock()
        let store = ClientIdentityStore(keychain: .inMemory())
        let handler = ClientCertificateChallengeHandler(store: store, now: { clock.now })
        let url = URL(string: Constants.apiBaseURLString)!
        let origin = ClientCertificateOrigin(host: TestHost.example, port: 443)
        let summary = try store.install(
            pkcs12: MutualTLSFixtures.data(.clientIdentity), passphrase: MutualTLSFixtures.passphrase, for: origin
        )
        let expiresAt = try #require(summary.expiresAt)
        clock.advance(by: expiresAt.timeIntervalSince(clock.now) - 3600)
        _ = handler.handle(ClientCertificateChallengeFixture.make(host: TestHost.example, port: 443))
        handler.recordResponse(for: url)
        _ = handler.handle(ClientCertificateChallengeFixture.make(host: TestHost.example, port: 443))
        #expect(NetworkError.from(URLError(.networkConnectionLost), url: url, certificates: handler) == .offline)

        clock.advance(by: 3600 + 60)
        _ = handler.handle(ClientCertificateChallengeFixture.make(host: TestHost.example, port: 443))
        #expect(NetworkError
            .from(URLError(.networkConnectionLost), url: url, certificates: handler) == .clientCertificateRejected)
    }

    @Test("A keychain that can't be read right now is asked again, not remembered as empty")
    func transientKeychainErrorIsNotCached() throws {
        let failing = FailureSwitch()
        let backing = KeychainClient.inMemory()
        let keychain = KeychainClient(
            save: { try backing.save($0, $1) },
            load: { key in
                if failing.isOn {
                    throw KeychainError.unexpectedStatus(-25308)
                }
                return try backing.load(key)
            },
            delete: { try backing.delete($0) }
        )
        let origin = ClientCertificateOrigin(host: TestHost.example, port: 443)
        try ClientIdentityStore(keychain: backing).install(
            pkcs12: MutualTLSFixtures.data(.clientIdentity), passphrase: MutualTLSFixtures.passphrase, for: origin
        )
        let store = ClientIdentityStore(keychain: keychain)

        #expect(store.summary(for: origin) == nil)
        failing.isOn = false
        #expect(store.summary(for: origin)?.subject == TestCertificate.subject)
    }

    @Test("A certificate whose index can't be saved is refused, so signing out can always find it")
    func indexFailureRefusesInstall() throws {
        let backing = KeychainClient.inMemory()
        let keychain = KeychainClient(
            save: { key, data in
                if key == "clientIdentity.index" {
                    throw KeychainError.unexpectedStatus(-25308)
                }
                try backing.save(key, data)
            },
            load: { try backing.load($0) },
            delete: { try backing.delete($0) }
        )
        let store = ClientIdentityStore(keychain: keychain)
        let origin = ClientCertificateOrigin(host: TestHost.example, port: 443)

        #expect(throws: ClientCertificateImportError.storage) {
            try store.install(
                pkcs12: MutualTLSFixtures.data(.clientIdentity), passphrase: MutualTLSFixtures.passphrase, for: origin
            )
        }
        #expect(try backing.load(origin.keychainKey) == nil)
        #expect(store.summary(for: origin) == nil)
    }

    @Test("A renewal whose index can't be saved keeps the certificate already installed")
    func indexFailureKeepsTheOldCertificate() throws {
        let backing = KeychainClient.inMemory()
        let origin = ClientCertificateOrigin(host: TestHost.example, port: 443)
        let installed = ClientIdentityStore(keychain: backing)
        try installed.install(
            pkcs12: MutualTLSFixtures.data(.clientIdentity), passphrase: MutualTLSFixtures.passphrase, for: origin
        )
        var failing = backing
        failing.save = { key, data in
            if key == "clientIdentity.index" {
                throw KeychainError.unexpectedStatus(-25308)
            }
            try backing.save(key, data)
        }
        let store = ClientIdentityStore(keychain: failing)

        #expect(throws: ClientCertificateImportError.storage) {
            try store.install(
                pkcs12: MutualTLSFixtures.data(.clientIdentity), passphrase: MutualTLSFixtures.passphrase, for: origin
            )
        }
        #expect(try backing.load(origin.keychainKey) != nil)
        #expect(store.summary(for: origin) != nil)
    }

    @Test("A certificate whose record can't be saved is not left listed as installed")
    func recordFailureLeavesNothingListed() {
        let backing = KeychainClient.inMemory()
        let origin = ClientCertificateOrigin(host: TestHost.example, port: 443)
        var failing = backing
        failing.save = { key, data in
            if key == origin.keychainKey {
                throw KeychainError.unexpectedStatus(-25308)
            }
            try backing.save(key, data)
        }

        #expect(throws: ClientCertificateImportError.storage) {
            try ClientIdentityStore(keychain: failing).install(
                pkcs12: MutualTLSFixtures.data(.clientIdentity), passphrase: MutualTLSFixtures.passphrase, for: origin
            )
        }
        #expect(ClientIdentityStore(keychain: backing).installedOrigins().isEmpty)
    }

    @Test("Server trust challenges are left to the trust evaluator")
    func ignoresOtherChallenges() {
        let handler = ClientCertificateChallengeHandler(store: ClientIdentityStore(keychain: .inMemory()))
        let challenge = ClientCertificateChallengeFixture.make(
            host: TestHost.example, port: 443, method: NSURLAuthenticationMethodServerTrust
        )
        #expect(handler.handle(challenge) == nil)
    }
}

private final class FailureSwitch: @unchecked Sendable {
    private let lock = NSLock()
    private var value = true

    var isOn: Bool {
        get { lock.withLock { value } }
        set { lock.withLock { value = newValue } }
    }
}

private final class MutableClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current = MockDate.date.addingTimeInterval(100_000_000)

    var now: Date {
        lock.lock()
        defer { lock.unlock() }
        return current
    }

    func advance(by seconds: TimeInterval) {
        lock.lock()
        current += seconds
        lock.unlock()
    }
}

private enum Constants {
    static let apiBaseURLString = "\(TestHost.exampleURLString)/api"
}
