import CoreModels
import DesignSystem
import FilesSupport
import Localization
import Testing
import TestUtils

struct FolderContentSummaryTests {
    private struct SummaryCase: Sendable, CustomTestStringConvertible {
        let folders: Int
        let files: Int
        let expected: String?

        var testDescription: String {
            "\(folders) folders, \(files) files"
        }
    }

    @Test("the summary names only the kinds present", arguments: [
        SummaryCase(folders: 0, files: 0, expected: nil),
        SummaryCase(folders: 2, files: 0, expected: L10n.Browse.folderCount(2)),
        SummaryCase(folders: 0, files: 13, expected: L10n.Browse.fileCount(13)),
        SummaryCase(folders: 1, files: 0, expected: L10n.Browse.folderCount(1)),
        SummaryCase(folders: 0, files: 1, expected: L10n.Browse.fileCount(1)),
    ])
    private func summary(testCase: SummaryCase) {
        #expect(FolderContentSummary.text(folders: testCase.folders, files: testCase.files) == testCase.expected)
    }

    @Test("with folders and files the summary names both")
    func summaryNamesBothKinds() {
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
