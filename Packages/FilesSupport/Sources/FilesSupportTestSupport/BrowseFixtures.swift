import CoreModels
import FilesClient
import Foundation
import TestUtils

public enum BrowseFixtures {
    /// The kind is the file extension unless given, which is how the server labels files.
    public static func file(
        _ name: String,
        in path: String = "",
        kind: String? = nil,
        size: Int64 = 0,
        modified: Date = MockDate.date
    ) -> FileItem {
        FileItem(
            name: name,
            path: path,
            dateModified: modified,
            size: size,
            kind: kind ?? (name as NSString).pathExtension
        )
    }

    public static func folder(_ name: String, in path: String = "") -> FileItem {
        FileItem(name: name, path: path, dateModified: MockDate.date, size: 0, kind: FileItem.directoryKind)
    }
}

public enum BrowseTestSupport {
    public static let serverURL: URL = {
        guard let url = URL(string: TestHost.exampleURLString) else {
            preconditionFailure("The test server URL literal is valid")
        }
        return url
    }()

    public static let fullAccess = FileAccess(
        canRead: true,
        canWrite: true,
        canUpload: true,
        canDelete: true,
        canShare: true,
        canDownload: true
    )
    public static let readOnlyAccess = FileAccess(
        canRead: true,
        canWrite: false,
        canUpload: false,
        canDelete: false,
        canShare: false,
        canDownload: true
    )
}

public extension FilesClient {
    func with(_ change: (inout FilesClient) -> Void) -> FilesClient {
        var copy = self
        change(&copy)
        return copy
    }
}
