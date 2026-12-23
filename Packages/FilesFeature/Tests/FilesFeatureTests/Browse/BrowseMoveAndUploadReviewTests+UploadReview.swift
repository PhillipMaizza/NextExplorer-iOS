import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

extension BrowseMoveAndUploadReviewTests {
    @Test("Cancelling a review that is still preparing closes it with nothing to discard")
    func cancellingTheUploadReviewSheetClosesIt() async {
        var state = makeState()
        state.uploads.uploadReview = UploadReviewFeature.State(
            serverURL: BrowseTestSupport.serverURL, startingDestination: SampleName.documents, preparingCount: 1
        )
        let store = BrowseFixtures.store(state)

        await store.send(.uploads(.uploadReview(.presented(.delegate(.cancelled))))) {
            $0.uploads.uploadReview = nil
        }
    }

    @Test("Cancelling a review discards the files staging already copied")
    func cancellingTheUploadReviewSheetDiscardsTheStagedFiles() async {
        var state = makeState()
        let files = [picked(TestFile.aPhoto, id: UUID(0)), picked(TestFile.bText, id: UUID(1))]
        state.uploads.uploadReview = UploadReviewFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            files: files,
            startingDestination: SampleName.documents
        )
        let discarded = LockIsolated<[[URL]]>([])
        let store = BrowseFixtures.store(state) {
            $0.uploadStaging.discard = { urls in discarded.withValue { $0.append(urls) } }
        }

        await store.send(.uploads(.uploadReview(.presented(.delegate(.cancelled))))) {
            $0.uploads.uploadReview = nil
        }
        await store.finish()
        #expect(discarded.value == [[
            URL(fileURLWithPath: TestPath.tmpAPhoto),
            URL(fileURLWithPath: TestPath.tmpBText),
        ]])
    }

    #if os(iOS)
        @Test(
            "Beginning an upload opens the review sheet and stages every file into it",
            .enabled(if: !BrowseUploadsFeature.shouldUploadDirectlyIntoFolder)
        )
        func beginningUploadOpensTheReviewSheetAndStartsStaging() async {
            let urls = [URL(fileURLWithPath: TestPath.tmpAPhoto), URL(fileURLWithPath: TestPath.tmpBPhoto)]
            let first = picked(TestFile.aPhoto, id: UUID(0))
            let second = picked(TestFile.bPhoto, id: UUID(1))
            let store = BrowseFixtures.store(makeState()) {
                $0.uploadStaging.stageDocuments = { _ in
                    AsyncStream<PickedFile> { continuation in
                        continuation.yield(first)
                        continuation.yield(second)
                        continuation.finish()
                    }
                }
            }

            await store.send(.uploads(.uploadSourcePicked(.documents(urls)))) {
                $0.uploads.uploadReview = UploadReviewFeature.State(
                    serverURL: BrowseTestSupport.serverURL,
                    startingDestination: SampleName.documents
                )
            }
            await store.receive(\.uploads.uploadReview.presented.stage) {
                $0.uploads.uploadReview?.preparingCount = 2
            }
            await store.receive(\.uploads.uploadReview.presented.filePrepared) {
                $0.uploads.uploadReview?.files.append(first)
                $0.uploads.uploadReview?.preparingCount = 1
            }
            await store.receive(\.uploads.uploadReview.presented.filePrepared) {
                $0.uploads.uploadReview?.files.append(second)
                $0.uploads.uploadReview?.preparingCount = 0
            }
            await store.receive(\.uploads.uploadReview.presented.stagingBatchFinished)
        }
    #endif
}
