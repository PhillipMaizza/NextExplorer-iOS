import CoreModels
import Foundation
import Keychain

public final class ClientIdentityStore: @unchecked Sendable {
    private struct Record: Codable, Equatable {
        let pkcs12: Data
        var passphrase: String
        var summary: ClientCertificateSummary
    }

    /// What is known about one origin. The record (bytes, passphrase, summary) is a cheap keychain
    /// read; the identity costs a password based key derivation, so it is decoded only when a
    /// handshake first asks for it, and then kept.
    private enum Entry {
        case missing
        case stored(Record, PKCS12Identity?)
    }

    private let keychain: KeychainClient
    private let lock = NSLock()
    private var entries: [ClientCertificateOrigin: Entry] = [:]
    private var changeObservers: [@Sendable (Change) -> Void] = []

    enum Change {
        /// One certificate was installed, replaced or removed.
        case changed
        /// Every certificate is gone (the last account signed out).
        case allRemoved
    }

    init(keychain: KeychainClient) {
        self.keychain = keychain
    }

    static let shared = ClientIdentityStore(keychain: .live(configuration: .clientIdentity))

    /// Validates and saves `pkcs12` for `origin`, replacing any certificate already there.
    @discardableResult
    func install(
        pkcs12: Data,
        passphrase: String,
        for origin: ClientCertificateOrigin
    ) throws(ClientCertificateImportError) -> ClientCertificateSummary {
        let decoded = try PKCS12Identity.decode(pkcs12, passphrase: passphrase)
        let record = Record(pkcs12: pkcs12, passphrase: passphrase, summary: decoded.summary)
        do {
            try updateIndex { $0.insert(origin) }
            defer { listIfStored(origin) }
            try keychain.save(origin.keychainKey, JSONEncoder().encode(record))
        } catch {
            throw .storage
        }
        setEntry(.stored(record, decoded), for: origin)
        notifyChange(.changed)
        return record.summary
    }

    /// Every origin with a certificate stored, kept beside the records so they can all be found
    /// and removed at a session boundary (the keychain wrapper has no way to list its items).
    /// Also counts every origin this process has looked up, so a keychain that can't be read at
    /// that moment never hides a certificate from removal.
    func installedOrigins() -> Set<ClientCertificateOrigin> {
        lock.withLock {
            let known = entries.compactMap { origin, entry in
                if case .stored = entry {
                    origin
                } else {
                    nil
                }
            }
            return ((try? loadIndex()) ?? []).union(known)
        }
    }

    /// Removes every certificate except those for `keep`: the servers an account is still
    /// signed in to. Signing out of the last account passes an empty set, so the next person to
    /// use the device can't reach an mTLS server with the previous user's identity.
    func removeAll(except keep: Set<ClientCertificateOrigin>) {
        let removing = installedOrigins().subtracting(keep)
        for origin in removing {
            remove(for: origin)
        }
        if keep.isEmpty, !removing.isEmpty {
            notifyChange(.allRemoved)
        }
    }

    /// A failed keychain delete leaves the certificate in place, so the caller reading the summary
    /// back sees the truth instead of a "None" that would come back on the next launch.
    func remove(for origin: ClientCertificateOrigin) {
        guard (try? keychain.delete(origin.keychainKey)) != nil else { return }
        listIfStored(origin)
        setEntry(.missing, for: origin)
        notifyChange(.changed)
    }

    private static let indexKey = "clientIdentity.index"

    /// Call with `lock` held. Throws when the keychain can't be read, so an update never
    /// overwrites the real index with an empty one.
    private func loadIndex() throws -> Set<ClientCertificateOrigin> {
        guard let data = try keychain.load(Self.indexKey) else { return [] }
        return (try? JSONDecoder().decode(Set<ClientCertificateOrigin>.self, from: data)) ?? []
    }

    private func updateIndex(_ change: (inout Set<ClientCertificateOrigin>) -> Void) throws {
        try lock.withLock {
            var origins = try loadIndex()
            change(&origins)
            if origins.isEmpty {
                try keychain.delete(Self.indexKey)
            } else {
                try keychain.save(Self.indexKey, JSONEncoder().encode(origins))
            }
        }
    }

    private func listIfStored(_ origin: ClientCertificateOrigin) {
        try? updateIndex { origins in
            guard let isStored = try? keychain.load(origin.keychainKey) != nil else { return }
            if isStored {
                origins.insert(origin)
            } else {
                origins.remove(origin)
            }
        }
    }

    /// Called after a certificate is installed, replaced or removed. Sessions use it to drop
    /// their pooled connections, which stay authenticated with the identity they opened with.
    func addChangeObserver(_ observer: @escaping @Sendable (Change) -> Void) {
        lock.withLock {
            changeObservers.append(observer)
        }
    }

    private func notifyChange(_ change: Change) {
        lock.lock()
        let observers = changeObservers
        lock.unlock()
        observers.forEach { $0(change) }
    }

    /// Cheap enough for a view to ask: no key derivation, at most one keychain read per origin.
    func summary(for origin: ClientCertificateOrigin) -> ClientCertificateSummary? {
        guard case let .stored(record, _) = entry(for: origin) else { return nil }
        return record.summary
    }

    func hasCertificate(for url: URL) -> Bool {
        guard let origin = ClientCertificateOrigin(url: url) else { return false }
        return summary(for: origin) != nil
    }

    /// Decodes the identity on first use. Called from URLSession delegate queues, never the main
    /// actor.
    func credential(for origin: ClientCertificateOrigin) -> URLCredential? {
        guard case let .stored(record, cached) = entry(for: origin) else { return nil }
        if let cached {
            return cached.credential
        }
        guard let decoded = try? PKCS12Identity.decode(record.pkcs12, passphrase: record.passphrase) else {
            return nil
        }
        lock.withLock {
            if case .stored(let current, nil) = entries[origin], current.pkcs12 == record.pkcs12 {
                entries[origin] = .stored(record, decoded)
            }
        }
        return decoded.credential
    }

    private func entry(for origin: ClientCertificateOrigin) -> Entry {
        lock.lock()
        let cached = entries[origin]
        lock.unlock()
        if let cached {
            return cached
        }
        guard let loaded = loadFromKeychain(origin) else {
            // The keychain could not be read just now (before first unlock, a transient error):
            // answer "none" for this handshake but ask again next time instead of caching it.
            return .missing
        }
        // An install or remove that landed while the keychain was being read wins.
        lock.lock()
        defer { lock.unlock() }
        if let raced = entries[origin] {
            return raced
        }
        entries[origin] = loaded
        return loaded
    }

    /// `nil` when the keychain itself failed; `.missing` only when it answered "no such item"
    /// (or held a record that no longer decodes).
    private func loadFromKeychain(_ origin: ClientCertificateOrigin) -> Entry? {
        let data: Data?
        do {
            data = try keychain.load(origin.keychainKey)
        } catch {
            return nil
        }
        guard let data, let record = try? JSONDecoder().decode(Record.self, from: data) else {
            return .missing
        }
        return .stored(record, nil)
    }

    private func setEntry(_ entry: Entry, for origin: ClientCertificateOrigin) {
        lock.withLock {
            entries[origin] = entry
        }
    }
}

extension KeychainConfiguration {
    static let clientIdentity = KeychainConfiguration(service: "app.nextplorer.clientIdentity")
}
