extension KeyedDecodingContainer {
    func value<T: Decodable>(_ key: Key, _ fallback: @autoclosure () throws -> T) throws -> T {
        try decodeIfPresent(T.self, forKey: key) ?? fallback()
    }

    func stringOrInt(_ key: Key) throws -> String {
        if let text = try? decode(String.self, forKey: key) {
            return text
        }
        return try String(decode(Int.self, forKey: key))
    }
}
