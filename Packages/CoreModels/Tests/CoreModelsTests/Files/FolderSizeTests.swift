@testable import CoreModels
import Foundation
import Testing
import TestUtils

@Suite("Folder size decoding")
struct FolderSizeTests {
    @Test(
        "a folder shows its size once indexed, even locked or dirty, and none while not indexed or excluded",
        arguments: [
            (index: 0, shownBytes: 4096 as Int64?, isDirty: false, isExcluded: false),
            (1, 9_000_000, true, false),
            (2, nil, false, false),
            (3, nil, false, true),
        ]
    )
    func batchEntry(index: Int, shownBytes: Int64?, isDirty: Bool, isExcluded: Bool) throws {
        let entry = try CoreModelsFixture.folderSizeBatchEntries.decode([FolderSize].self)[index]
        #expect(entry.sizeBytes == shownBytes)
        #expect(entry.shownBytes == shownBytes)
        #expect(entry.isDirty == isDirty)
        #expect(entry.isExcluded == isExcluded)
    }

    @Test("edge case: a negative size reads as unknown")
    func negativeSize() throws {
        let entry = try CoreModelsFixture.folderSizeNegativeSize.decode(FolderSize.self)
        #expect(entry.sizeBytes == nil)
        #expect(entry.shownBytes == nil)
    }
}
