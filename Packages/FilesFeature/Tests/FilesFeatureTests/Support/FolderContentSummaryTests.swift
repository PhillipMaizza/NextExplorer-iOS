import CoreModels
import DesignSystem
@testable import FilesFeature
@testable import FilesSupport
import Localization
import Testing
import TestUtils

struct FolderContentSummaryTests {
    @Test
    func summaryNamesOnlyTheKindsPresent() {
        #expect(FolderContentSummary.text(folders: 0, files: 0) == nil)
        #expect(FolderContentSummary.text(folders: 2, files: 0) == L10n.Browse.folderCount(2))
        #expect(FolderContentSummary.text(folders: 0, files: 13) == L10n.Browse.fileCount(13))
        #expect(
            FolderContentSummary.text(folders: 1, files: 13)
                == L10n.Browse.contentSummary(L10n.Browse.folderCount(1), L10n.Browse.fileCount(13))
        )
    }

    @Test
    func crumbsNameEveryFolderOnThePathAndThePersonalRoot() {
        #expect(PathCrumb.trail(for: "").isEmpty)
        #expect(PathCrumb.trail(for: TestPath.filesDocuments) == [
            PathCrumb(title: TestFolder.files, path: TestFolder.files),
            PathCrumb(title: SampleName.documents, path: TestPath.filesDocuments),
        ])
        #expect(PathCrumb.trail(for: "personal/Documents").map(\.title) == [
            L10n.Browse.myFiles,
            SampleName.documents,
        ])
    }
}
