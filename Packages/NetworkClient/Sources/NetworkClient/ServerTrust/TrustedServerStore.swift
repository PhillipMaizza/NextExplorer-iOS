import CoreModels
import Foundation
import Keychain
import Synchronization

public final class TrustedServerStore: Sendable {
    public enum Failure: Equatable, Sendable {
        case untrusted(PresentedCertificate)
        case changed(PresentedCertificate)

        public var certificate: PresentedCertificate {
            switch self {
            case let .untrusted(certificate), let .changed(certificate): certificate
            }
        }
    }

    /// A handshake fails within moments of the challenge; a failure this old is about something else.
    private static let attributionWindow: TimeInterval = 10
    private static let indexKey = "trustedServers.index"

    private let keychain: KeychainClient
    private let now: @Sendable () -> Date
    private let failures = Mutex<[ClientCertificateOrigin: (Failure, Date)]>([:])

    public init(keychain: KeychainClient, now: @escaping @Sendable () -> Date = { Date() }) {
        self.keychain = keychain
        self.now = now
    }

    public static let shared = TrustedServerStore(keychain: .live(configuration: .trustedServers))

    func isTrusted(_ certificate: PresentedCertificate) -> Bool {
        pin(for: certificate.origin) == certificate.publicKeyHash
    }

    func hasPin(for origin: ClientCertificateOrigin) -> Bool {
        pin(for: origin) != nil
    }

    public func trust(_ certificate: PresentedCertificate) throws {
        let origin = certificate.origin
        var index = try loadIndex()
        index.insert(origin)
        try keychain.save(Self.indexKey, JSONEncoder().encode(index))
        try keychain.save(key(origin), certificate.publicKeyHash)
        failures.withLock { $0[origin] = nil }
    }

    /// Every trusted server except `keep`, for a sign out that leaves none behind (an empty set
    /// forgets them all).
    public func forget(except keep: Set<ClientCertificateOrigin>) throws {
        let index = try loadIndex()
        for origin in index.subtracting(keep) {
            try keychain.delete(key(origin))
        }
        try keychain.save(Self.indexKey, JSONEncoder().encode(index.intersection(keep)))
    }

    func record(_ failure: Failure) {
        failures.withLock { $0[failure.certificate.origin] = (failure, now()) }
    }

    public func recentFailure(for url: URL?) -> Failure? {
        guard let url, let origin = ClientCertificateOrigin(url: url) else { return nil }
        return failures.withLock { recorded in
            guard let (failure, date) = recorded[origin], now().timeIntervalSince(date) <= Self.attributionWindow
            else { return nil }
            return failure
        }
    }

    private func pin(for origin: ClientCertificateOrigin) -> Data? {
        try? keychain.load(key(origin))
    }

    private func loadIndex() throws -> Set<ClientCertificateOrigin> {
        guard let data = try keychain.load(Self.indexKey) else { return [] }
        return try JSONDecoder().decode(Set<ClientCertificateOrigin>.self, from: data)
    }

    private func key(_ origin: ClientCertificateOrigin) -> String {
        "trustedServer.\(origin.host):\(origin.port)"
    }
}

public extension KeychainConfiguration {
    static let trustedServers = KeychainConfiguration(service: "app.nextplorer.trustedServers")
}
