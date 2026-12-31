import Foundation
import Synchronization

public enum MockDate {
    public static let date = Date(timeIntervalSince1970: 1_700_000_000)
    public static let utc = TimeZone(identifier: "UTC") ?? .gmt
    public static let english = Locale(identifier: "en_US")
    public static let milliseconds = Int64(date.timeIntervalSince1970 * 1000)
}

public enum TestID {
    private static let counter = Mutex(0)
    private static let processID = Int(ProcessInfo.processInfo.processIdentifier)

    private static func next() -> Int {
        counter.withLock { value in
            value += 1
            return value
        }
    }

    /// A name no other call in the process shares, for temporary directories and store scopes.
    public static func name() -> String {
        "test-\(processID)-\(next())"
    }

    public static func defaultsSuite() -> String {
        FileManager.default.temporaryDirectory.appendingPathComponent(name()).path
    }

    /// A UUID no other call in any test process shares: the whole pid, not its low 16 bits.
    public static func uuid() -> UUID {
        UUID(uuidString: String(format: "%08x-0000-0000-0000-", processID) + String(
            format: "%012d",
            next()
        )) ?? UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
    }
}

public func temporaryFolder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name(), isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}
