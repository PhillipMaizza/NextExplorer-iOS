import CoreModels
import FilesClient
@testable import FilesPreview
import Foundation
import Testing
import TestUtils

struct PreviewDocumentTests {
    @Test("Only what the server can preview is asked from it, other documents come down raw", arguments: [
        (TestKind.pdf, false), (TestKind.word, true), (TestKind.pages, true), (TestKind.numbers, true),
        (TestKind.usdz, true),
    ])
    func source(kind: String, isRaw: Bool) async throws {
        let serverURL = try #require(URL(string: TestHost.serverURLString))
        let item = FileItem(name: "file", path: "", dateModified: MockDate.date, size: 5, kind: kind)
        let preview = URL(filePath: "/preview")
        let raw = URL(filePath: "/raw")
        var client = FilesClient.previewValue
        client.previewFile = { _, _ in preview }
        client.downloadRawFile = { _, _ in raw }
        #expect(try await client.previewDocument(serverURL, item) == (isRaw ? raw : preview))
    }
}
