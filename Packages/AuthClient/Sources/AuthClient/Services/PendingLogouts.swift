import CoreModels
import Foundation
import Keychain

struct PendingLogouts: Sendable {
    private struct Entry: Codable {
        let credentials: SessionCredentials
        let signedOutAt: Date
    }

    private enum Constants {
        static let storageKey = "pendingLogouts"
        static let retention: TimeInterval = 30 * TimeInterval.day
    }

    let keychainClient: KeychainClient

    func add(_ credentials: SessionCredentials, at date: Date) {
        change { $0 + [Entry(credentials: credentials, signedOutAt: date)] }
    }

    func sessions(now: Date) -> [SessionCredentials] {
        change { $0.filter { now.timeIntervalSince($0.signedOutAt) < Constants.retention } }.map(\.credentials)
    }

    func remove(_ sessions: [SessionCredentials]) {
        change { $0.filter { !sessions.contains($0.credentials) } }
    }

    @discardableResult
    private func change(_ update: ([Entry]) -> [Entry]) -> [Entry] {
        guard let data = try? keychainClient.load(Constants.storageKey) ?? Data() else { return [] }
        let stored = (try? JSONDecoder().decode([Entry].self, from: data)) ?? []
        let updated = update(stored)
        guard updated.count != stored.count else { return updated }
        if updated.isEmpty {
            try? keychainClient.delete(Constants.storageKey)
        } else if let encoded = try? JSONEncoder().encode(updated) {
            try? keychainClient.save(Constants.storageKey, encoded)
        }
        return updated
    }
}
