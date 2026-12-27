import CoreModels
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@MainActor
struct InspectorPreviewKindTests {
    @Test("The inspector shows a document or first lines, and nothing of a Google shortcut's link", arguments: [
        (TestKind.pages, InspectorPreview.Kind.document), (TestKind.usdz, .document), (TestKind.epub, .documentPicture),
        (TestKind.text, .text), (TestKind.googleDocument, nil),
    ])
    func kind(of fileKind: String, expected: InspectorPreview.Kind?) {
        let item = FileItem(name: "file", path: "", dateModified: MockDate.date, size: 5, kind: fileKind)
        #expect(InspectorPreview.Kind(item) == expected)
    }
}
