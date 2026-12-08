import CoreModels
@testable import FilesClient
import Foundation
import Testing
import TestUtils

enum OfflineDiskConstants {
    static let scopePrefix = "offline-disk-"
    static let sourcePrefix = "offline-disk-src-"
    static let docsSibling = TestFolder.docs2
    static let docsSub = "Docs/sub"
    static let staleSizeDelta: Int64 = 1
}

protocol OfflineFileStoreDiskSupport {}

extension OfflineFileStoreDiskSupport {
    func makeScope() -> String {
        "\(OfflineDiskConstants.scopePrefix)\(TestID.name())"
    }

    @discardableResult
    func seed(
        _ name: String,
        in folder: String,
        bytes: Int,
        scope: String,
        modified: Date = MockDate.date
    ) throws -> FileItem {
        let item = FileItem(name: name, path: folder, dateModified: modified, size: Int64(bytes), kind: TestKind.text)
        let source = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(OfflineDiskConstants.sourcePrefix)\(TestID.name())")
        try Data(repeating: 0x61, count: bytes).write(to: source)
        _ = try OfflineCache.store(downloadedURL: source, item: item, scope: scope)
        return item
    }

    func root(_ path: String, isDirectory: Bool = true) -> OfflinePinnedRoot {
        OfflinePinnedRoot(path: path, isDirectory: isDirectory)
    }

    // MARK: sizes
}
