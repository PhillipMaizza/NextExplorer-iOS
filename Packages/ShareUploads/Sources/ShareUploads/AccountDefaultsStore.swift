import Foundation

final class AccountDefaultsStore<Value: Codable>: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key: String
    private let lock = NSLock()

    init(defaults: UserDefaults, key: String) {
        self.defaults = defaults
        self.key = key
    }

    func read() -> [String: Value] {
        lock.withLock { decode() }
    }

    func update(_ change: (inout [String: Value]) -> Void) {
        lock.withLock {
            var values = decode()
            change(&values)
            if let data = try? JSONEncoder().encode(values) {
                defaults.set(data, forKey: key)
            }
        }
    }

    private func decode() -> [String: Value] {
        guard let data = defaults.data(forKey: key) else { return [:] }
        return (try? JSONDecoder().decode([String: Value].self, from: data)) ?? [:]
    }
}
