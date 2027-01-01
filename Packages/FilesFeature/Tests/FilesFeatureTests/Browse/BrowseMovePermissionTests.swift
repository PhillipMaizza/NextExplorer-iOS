import CoreModels
@testable import FilesFeature
import FilesSupportTestSupport
import Testing
import TestUtils

@MainActor
struct BrowseMovePermissionTests {
    @Test("Moving here is offered only when the folder lets you delete, and not while its access is unknown")
    func moveHereNeedsDeleteAccess() {
        var state = BrowseFixtures.loadedState(SampleName.documents, items: [])
        state.access = BrowseTestSupport.fullAccess
        #expect(state.canMoveHere)

        state.access = BrowseTestSupport.readOnlyAccess
        #expect(!state.canMoveHere)

        state.access = FileAccess(
            canRead: true,
            canWrite: true,
            canUpload: true,
            canDelete: false,
            canShare: true,
            canDownload: true
        )
        #expect(!state.canMoveHere)

        state.access = nil
        #expect(!state.canMoveHere)
    }
}
