import Foundation

public final class InMemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]

    override public func object(forKey key: String) -> Any? {
        values[key]
    }

    override public func set(_ value: Any?, forKey key: String) {
        values[key] = value
    }

    override public func removeObject(forKey key: String) {
        values[key] = nil
    }

    override public func dictionaryRepresentation() -> [String: Any] {
        values
    }
}
