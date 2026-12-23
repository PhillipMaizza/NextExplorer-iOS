import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSettings
import FilesSupport
import FilesSupportTestSupport
import Foundation
import ShareUploads
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseUploadsFeatureTests {
    private let scan = URL(fileURLWithPath: TestPath.tmpAPhoto)

    private func state() -> BrowseUploadsFeature.State {
        BrowseUploadsFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: TestFolder.docs)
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

    @Test("Shared files ask the screen to open the review, which may first have to close a preview")
    func sharedFilesAskForTheReview() async {
        let store = store(state())

        await store.send(.receiveSharedFiles([scan]))
        await store.receive(.delegate(.reviewWanted([scan], startingAt: nil)))
    }

    @Test("Shared files with no preview open the review in the folder on screen")
    func sharedFilesOpenTheReview() async {
        let file = picked(UUID(0))
        let store = store(state(), staged: [file])

        await store.send(.reviewSharedFiles([scan], startingAt: nil)) {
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

    @Test("Files dropped on a file are never staged, and on a folder the screen is asked whether it takes them")
    func aDropOnAFolderAsksTheScreen() async {
        let store = store(state())
        let folder = BrowseFixtures.folder(TestFolder.archive)

        await store.send(.filesDroppedOnFolder([scan], folder: BrowseFixtures.file(TestFile.aText)))
        await store.send(.filesDroppedOnFolder([scan], folder: folder))
        await store.receive(.delegate(.folderDropWanted([scan], folder: folder)))
    }

    @Test("A drop the screen allows is staged and requested into that folder")
    func anAllowedDropIsStagedAndRequested() async {
        let file = picked(UUID(0))
        let folder = BrowseFixtures.folder(TestFolder.archive)
        let store = store(state(), staged: [file])

        await store.send(.folderDropAllowed([scan], folder: folder))
        await store.receive(\.directUploadStaged)
        await store.receive(\.delegate.uploadRequested)
    }

    @Test("Nothing picked or dropped is ignored, so no review opens and nothing is staged")
    func nothingPickedOrDroppedIsIgnored() async {
        let store = store(state())

        await store.send(.uploadSourcePicked(.documents([])))
        await store.send(.filesDropped([]))
        await store.send(.receiveSharedFiles([]))
    }

    @Test("Files shared in while a review is open join that review instead of opening another")
    func sharedFilesJoinAnOpenReview() async {
        let file = picked(UUID(0))
        var initial = state()
        initial.uploadReview = UploadReviewFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            startingDestination: TestFolder.docs
        )
        let store = store(initial, staged: [file])
        store.dependencies.uploadDefaults = .inMemory([:], activeAccountID: TestAccountID.opaque)

        await store.send(.receiveSharedFiles([scan]))
        await store.receive(\.uploadReview.presented.stage) { $0.uploadReview?.preparingCount = 1 }
        await store.receive(\.uploadReview.presented.filePrepared) {
            $0.uploadReview?.files = [file]
            $0.uploadReview?.preparingCount = 0
        }
        await store.receive(\.uploadReview.presented.stagingBatchFinished)
    }

    @Test("Shared files go straight to the folder the account uploads to without asking")
    func sharedFilesGoStraightToTheDefaultFolder() async {
        let file = picked(UUID(0))
        let store = store(state(), staged: [file])
        store.dependencies.uploadDefaults = .inMemory(
            [TestAccountID.opaque: UploadDefaults(folderPath: TestFolder.archive, shouldUploadWithoutAsking: true)],
            activeAccountID: TestAccountID.opaque
        )

        await store.send(.receiveSharedFiles([scan]))
        await store.receive(\.directUploadStaged)
        await store.receive(\.delegate.uploadRequested)
    }

    @Test("A confirmed review with no files or no destination closes and requests nothing")
    func aConfirmedEmptyReviewRequestsNothing() async {
        var initial = state()
        initial.uploadReview = UploadReviewFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            startingDestination: TestFolder.docs
        )
        let store = store(initial)

        await store.send(.uploadReview(.presented(.delegate(.confirmed(files: [], destination: TestFolder.docs))))) {
            $0.uploadReview = nil
        }
    }
}
