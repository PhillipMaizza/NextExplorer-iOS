import Foundation

public final class InMemoryDefaults: UserDefaults, @unchecked Sendable {
    private let lock = NSLock() // a `Mutex` cannot hand out `Any`, which is not `Sendable`
    private var values: [String: Any] = [:]

    public init() {
        super.init(suiteName: TestID.name())!
    }

    override public func object(forKey key: String) -> Any? {
        lock.withLock { values[key] }
    }

    override public func set(_ value: Any?, forKey key: String) {
        lock.withLock { values[key] = value }
    }

    override public func removeObject(forKey key: String) {
        lock.withLock { values[key] = nil }
    }

    override public func dictionaryRepresentation() -> [String: Any] {
        lock.withLock { values }
    }
}
