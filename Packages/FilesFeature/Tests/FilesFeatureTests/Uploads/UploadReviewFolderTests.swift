import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSettings
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UploadReviewFolderTests {
    @Test(
        "The open folder is preselected only when it takes uploads, a folder from Settings always wins",
        arguments: [
            (BrowseTestSupport.fullAccess, String?.none, String?.none),
            (BrowseTestSupport.fullAccess, "", nil),
            (BrowseTestSupport.readOnlyAccess, nil, ""),
            (BrowseTestSupport.readOnlyAccess, "", ""),
            (BrowseTestSupport.readOnlyAccess, TestFolder.inbox, TestFolder.inbox),
        ]
    )
    func preselectedFolder(access: FileAccess, chosen: String?, startingAt: String?) async {
        let scan = URL(fileURLWithPath: TestPath.tmpAPhoto)
        let state = BrowseFixtures.loadedState(TestFolder.docs, access: access)
        let store = BrowseFixtures.store(state) {
            $0.uploadStaging.stageDocuments = { _ in AsyncStream { $0.finish() } }
        }

        await store.send(.uploads(.delegate(.reviewWanted([scan], startingAt: chosen))))
        await store.receive(.uploads(.reviewSharedFiles([scan], startingAt: startingAt))) {
            $0.uploads.uploadReview = .init(
                serverURL: BrowseTestSupport.serverURL,
                startingDestination: startingAt ?? TestFolder.docs
            )
        }
        await store.receive(\.uploads.uploadReview.presented.stage) { $0.uploads.uploadReview?.preparingCount = 1 }
        await store.receive(\.uploads.uploadReview.presented.stagingBatchFinished) {
            $0.uploads.uploadReview?.preparingCount = 0
            $0.uploads.uploadReview?.skippedCount = 1
            $0.uploads.uploadReview?.staging = .failed
        }
    }
}
