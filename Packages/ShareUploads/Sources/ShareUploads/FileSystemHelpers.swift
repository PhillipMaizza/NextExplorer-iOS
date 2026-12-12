import Foundation

struct FileOperations: Sendable {
    var moveItem: @Sendable (_ source: URL, _ destination: URL) throws -> Void = {
        try FileManager.default.moveItem(at: $0, to: $1)
    }

    var removeItem: @Sendable (URL) -> Void = { try? FileManager.default.removeItem(at: $0) }
}

extension URL {
    var modifiedAt: Date? {
        try? resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }
}

extension FileManager {
    func names(in directory: URL) -> [String] {
        (try? contentsOfDirectory(atPath: directory.path)) ?? []
    }
}

extension String {
    var isBatchID: Bool {
        UUID(uuidString: self) != nil
    }
}
