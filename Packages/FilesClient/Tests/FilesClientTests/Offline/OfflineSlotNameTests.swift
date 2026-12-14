import CoreModels
@testable import FilesClient
import Foundation
import Testing
import TestUtils

@Suite("Offline slot file names")
struct OfflineSlotNameTests {
    @Test("A server file named like a sidecar keeps its own file inside the slot", arguments: [".meta", ".path"])
    func aSidecarNameIsNotUsedForTheFile(name: String) {
        let item = FileItem(
            name: name,
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 4,
            kind: TestKind.text
        )
        let slot = OfflineCache.slot(for: item, create: false, scope: TestID.name())

        #expect(slot?.fileURL.lastPathComponent == "_" + name)
        #expect(slot?.fileURL != slot?.metaURL)
        #expect(OfflineCache.dataFileName(TestFile.aText) == TestFile.aText)
    }
}
