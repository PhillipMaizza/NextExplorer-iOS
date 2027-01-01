import CoreModels
import FilesSupport
import Foundation
import Localization
import Testing
import TestUtils

struct FileMetadataKnownDatesTests {
    @Test(arguments: [
        (MockDate.date, MockDate.date, [L10n.FileInfo.rowDateModified, L10n.FileInfo.rowDateCreated]),
        (FileItem.unknownDate, MockDate.date, [L10n.FileInfo.rowDateCreated]),
        (MockDate.date, FileItem.unknownDate, [L10n.FileInfo.rowDateModified]),
        (FileItem.unknownDate, FileItem.unknownDate, []),
    ])
    func aDateTheServerDidNotSendIsLeftOut(modified: Date, created: Date, titles: [String]) {
        let metadata = FileMetadata(
            path: TestFile.aText,
            name: TestFile.aText,
            kind: "txt",
            size: 1,
            dateModified: modified,
            dateCreated: created
        )

        #expect(metadata.knownDates.map(\.title) == titles)
    }
}
