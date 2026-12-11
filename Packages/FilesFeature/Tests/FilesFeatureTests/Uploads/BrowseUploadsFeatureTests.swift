import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseUploadsFeatureTests {
    private let scan = URL(fileURLWithPath: TestPath.tmpAPhoto)

    private func state(hasPreview: Bool = false) -> BrowseUploadsFeature.State {
        BrowseUploadsFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            directoryPath: TestFolder.docs,
            access: BrowseTestSupport.fullAccess,
            hasPreview: hasPreview
        )
    }

    private nonisolated func picked(_ id: UUID) -> PickedFile {
        PickedFile(id: id, fileURL: URL(fileURLWithPath: TestPath.tmpAPhoto), fileName: TestFile.aPhoto, size: 10)
    }

    private func store(
        _ state: BrowseUploadsFeature.State,
        staged: [PickedFile] = []
    ) -> TestStoreOf<BrowseUploadsFeature> {
        TestStore(initialState: state) {
            BrowseUploadsFeature()
        } withDependencies: {
            $0.uploadStaging = UploadStagingClient(
                stageDocuments: { _ in
                    AsyncStream { continuation in
                        for file in staged {
                            continuation.yield(file)
                        }
                        continuation.finish()
                    }
                },
                stagePhotos: { _ in AsyncStream { $0.finish() } },
                stageCameraCapture: { _ in nil },
                discard: { _ in },
                sweepStale: {}
            )
        }
    }

    @Test("Shared files under an open preview ask the screen to close it before the review opens")
    func sharedFilesUnderAPreviewAskForItToClose() async {
        let store = store(state(hasPreview: true))

        await store.send(.receiveSharedFiles([scan]))
        await store.receive(.delegate(.closePreviewFirst([scan], startingAt: nil)))
    }

    @Test("Shared files with no preview open the review in the folder on screen")
    func sharedFilesOpenTheReview() async {
        let file = picked(UUID(0))
        let store = store(state(), staged: [file])

        await store.send(.receiveSharedFiles([scan]))
        await store.receive(.reviewSharedFiles([scan], startingAt: nil)) {
            $0.uploadReview = UploadReviewFeature.State(
                serverURL: BrowseTestSupport.serverURL,
                startingDestination: TestFolder.docs
            )
        }
        await store.receive(\.uploadReview.presented.stage) { $0.uploadReview?.preparingCount = 1 }
        await store.receive(\.uploadReview.presented.filePrepared) {
            $0.uploadReview?.files = [file]
            $0.uploadReview?.preparingCount = 0
        }
        await store.receive(\.uploadReview.presented.stagingBatchFinished)
    }

    @Test("A drop where nothing could be staged tells the screen, which shows the error")
    func nothingStagedTellsTheScreen() async {
        let store = store(state())

        await store.send(.directUploadStaged([], destination: TestFolder.docs, requested: 1))
        await store.receive(.delegate(.stagingFailed))
    }

    @Test("Confirming the review hands the files up with their destination and closes it")
    func confirmingHandsTheFilesUp() async {
        let file = picked(UUID(0))
        var initial = state()
        initial.uploadReview = UploadReviewFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            files: [file],
            startingDestination: TestFolder.docs
        )
        let store = store(initial)

        await store.send(.uploadReview(.presented(.delegate(.confirmed(
            files: [file],
            destination: TestFolder.docs
        ))))) {
            $0.uploadReview = nil
        }
        await store.receive(.delegate(.uploadRequested([PendingUpload(
            id: file.id,
            fileURL: file.fileURL,
            fileName: TestFile.aPhoto,
            destination: TestFolder.docs,
            size: 10
        )])))
    }

    @Test("Files dropped on a folder this screen cannot upload to are never staged", arguments: [false, true])
    func aRefusedDropIsNeverStaged(isFolder: Bool) async {
        var refused = state()
        refused.access = isFolder ? BrowseTestSupport.readOnlyAccess : BrowseTestSupport.fullAccess
        let target = isFolder ? BrowseFixtures.folder(TestFolder.archive) : BrowseFixtures.file(TestFile.aText)
        let store = store(refused)

        await store.send(.filesDroppedOnFolder([scan], folder: target))
    }
}
