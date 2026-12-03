@testable import FilesFeature
import SwiftUI
import Testing

struct FileListViewModeTests {
    @Test(arguments: [
        (FileListViewMode.list, FileListViewMode.grid),
        (FileListViewMode.grid, FileListViewMode.list),
    ])
    func toggledSwapsMode(mode: FileListViewMode, expected: FileListViewMode) {
        #expect(mode.toggled == expected)
    }

    @Test(arguments: [
        (FileGridMetrics.Content.files, FileGridMetrics.rowSpacing),
        (.folders, FileGridMetrics.spacing),
    ])
    func gridRowSpacingFollowsContent(content: FileGridMetrics.Content, spacing: CGFloat) {
        #expect(content.rowSpacing == spacing)
    }
}
