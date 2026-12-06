import Dependencies
import Foundation

public extension KeychainClient {
    static func inMemory() -> KeychainClient {
        let storage = LockIsolated<[String: Data]>([:])
        return KeychainClient(
            save: { key, data in storage.withValue { $0[key] = data } },
            load: { key in storage.value[key] },
            delete: { key in storage.withValue { _ = $0.removeValue(forKey: key) } }
        )
    }

    static let previewValue: KeychainClient = .inMemory()
}
