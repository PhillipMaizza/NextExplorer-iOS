import CoreModels
@testable import FilesFeature
import Testing
import TestUtils

@MainActor
struct TrashNavigationDepthTests {
    private let folder = TrashItem(id: "t2", name: SampleName.photos, isDirectory: true, shareCount: 1)
    private let opened = TrashTextPreview.Opened(itemID: "t3", path: "", name: SampleName.notesText)

    @Test(
        "Each page pushed over the trash list adds one level: the folder, a text page, and a text page inside the folder"
    )
    func depthCountsEveryPushedPage() {
        var state = TrashFeature.State(serverURL: TestHost.serverURL)
        #expect(state.navigationDepth == 0)

        state.text = .loading(opened)
        #expect(state.navigationDepth == 1)

        state.folder = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        #expect(state.navigationDepth == 2)

        state.folder?.text = .loading(opened)
        #expect(state.navigationDepth == 3)

        state.text = .closed
        #expect(state.navigationDepth == 2)
    }
}
