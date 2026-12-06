import Foundation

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
