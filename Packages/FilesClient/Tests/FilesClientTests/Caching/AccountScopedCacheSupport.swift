import CoreModels
import CryptoKit
@testable import FilesClient
import Foundation
import Testing
import TestUtils

protocol AccountScopedCacheSupport {}

extension AccountScopedCacheSupport {
    var serverURL: URL {
        URL(string: TestHost.exampleURLString) ?? URL(fileURLWithPath: "/")
    }

    var accountA: String {
        TestAccountID.alice
    }

    var accountB: String {
        TestAccountID.bob
    }

    var fetchedAt: Date {
        MockDate.date.addingTimeInterval(1000)
    }

    func makeRoot() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("scoped-cache-\(TestID.name())")
    }

    func listing(_ name: String) -> BrowseResult {
        BrowseResult(
            items: [FileItem(
                name: name,
                path: TestPath.docsLowercase,
                dateModified: fetchedAt,
                size: 1,
                kind: TestKind.text
            )],
            access: FileAccess(
                canRead: true, canWrite: false, canUpload: false,
                canDelete: false, canShare: false, canDownload: true
            ),
            path: TestPath.docsLowercase
        )
    }
}
