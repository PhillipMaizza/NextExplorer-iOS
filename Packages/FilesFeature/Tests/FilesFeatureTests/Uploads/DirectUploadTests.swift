import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSettings
import FilesSupport
import Foundation
import Localization
import ShareUploads
import Testing
import TestUtils

@Suite(.isolatedDependencies, .enabled(if: BrowseUploadsFeature.shouldUploadDirectlyIntoFolder))
@MainActor
struct DirectUploadTests {
    private let serverURL = URL(string: TestHost.exampleURLString)!

    private func state(directoryPath: String) -> BrowseFeature.State {
        BrowseFeature.State(serverURL: serverURL, directoryPath: directoryPath, title: TestFolder.docs)
    }

    private nonisolated func picked(_ name: String, id: UUID) -> PickedFile {
        PickedFile(id: id, fileURL: URL(fileURLWithPath: "/tmp/\(name)"), fileName: name, size: 10)
    }

    private func staging(_ files: [PickedFile]) -> UploadStagingClient {
        UploadStagingClient(
            stageDocuments: { _ in
                AsyncStream { continuation in
                    for file in files {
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

    @Test
    func droppedFilesUploadToTheFolderOnScreenWithoutTheReviewSheet() async {
        let files = [picked(TestFile.aPhoto, id: UUID(0)), picked(TestFile.bText, id: UUID(1))]
        let store = TestStore(initialState: state(directoryPath: SampleName.documents)) {
            BrowseFeature()
        } withDependencies: {
            $0.uploadStaging = staging(files)
        }

        await store.send(.uploads(.filesDropped([
            URL(fileURLWithPath: TestPath.tmpAPhoto),
            URL(fileURLWithPath: TestPath.tmpBText),
        ])))
        await store.receive(\.uploads.directUploadStaged)
        await store.receive(\.uploads.delegate.uploadRequested)
        await store.receive(\.delegate)
        #expect(store.state.uploads.uploadReview == nil)
    }

    @Test("A drop at the root has no folder to ask about: it goes to the root, no review sheet")
    func droppedFilesAtTheRootSkipTheReviewSheet() async {
        let files = [picked(TestFile.aPhoto, id: UUID(0))]
        let store = TestStore(initialState: state(directoryPath: "")) {
            BrowseFeature()
        } withDependencies: {
            $0.uploadStaging = staging(files)
        }

        await store.send(.uploads(.filesDropped([URL(fileURLWithPath: TestPath.tmpAPhoto)])))
        await store.receive(\.uploads.directUploadStaged)
        await store.receive(\.uploads.delegate.uploadRequested)
        await store.receive(\.delegate)
        #expect(store.state.uploads.uploadReview == nil)
    }

    @Test("The upload button in a folder uploads to that folder")
    func uploadButtonInAFolderSkipsTheReviewSheet() async {
        let files = [picked(TestFile.aPhoto, id: UUID(0))]
        let store = TestStore(initialState: state(directoryPath: SampleName.documents)) {
            BrowseFeature()
        } withDependencies: {
            $0.uploadStaging = staging(files)
        }

        await store.send(.uploads(.uploadSourcePicked(.documents([URL(fileURLWithPath: TestPath.tmpAPhoto)]))))
        await store.receive(\.uploads.directUploadStaged)
        await store.receive(\.uploads.delegate.uploadRequested)
        await store.receive(\.delegate)
        #expect(store.state.uploads.uploadReview == nil)
    }

    @Test("Only the upload button at the root asks where the files go")
    func uploadButtonAtTheRootOpensTheReviewSheet() async {
        let photo = picked(TestFile.aPhoto, id: UUID(0))
        let store = TestStore(initialState: state(directoryPath: "")) {
            BrowseFeature()
        } withDependencies: {
            $0.uploadStaging = staging([photo])
        }

        await store.send(.uploads(.uploadSourcePicked(.documents([URL(fileURLWithPath: TestPath.tmpAPhoto)])))) {
            $0.uploads.uploadReview = UploadReviewFeature.State(serverURL: serverURL, startingDestination: "")
        }
        await store.receive(\.uploads.uploadReview.presented.stage) {
            $0.uploads.uploadReview?.preparingCount = 1
        }
        await store.receive(\.uploads.uploadReview.presented.filePrepared) {
            $0.uploads.uploadReview?.files.append(photo)
            $0.uploads.uploadReview?.preparingCount = 0
        }
        await store.receive(\.uploads.uploadReview.presented.stagingBatchFinished)
    }

    @Test("A dropped folder gets a folder of its own, as on the web: never merged into one of the same name")
    func droppedFolderUploadsIntoAReservedFolder() async {
        let trip = SampleName.documents
        let files = [
            picked("\(trip)/a.jpg", id: UUID(0)),
            picked("\(trip)/Day 1/b.jpg", id: UUID(1)),
            picked(TestFile.bText, id: UUID(2)),
        ]
        let reserved = LockIsolated<[[String]]>([])
        let store = TestStore(initialState: state(directoryPath: TestFolder.inbox)) {
            BrowseFeature()
        } withDependencies: {
            $0.uploadStaging = staging(files)
            $0.filesClient.reserveFolderUpload = { _, destination, folder in
                reserved.withValue { $0.append([destination, folder]) }
                return "\(folder) (1)"
            }
        }

        await store.send(.uploads(.filesDropped([URL(fileURLWithPath: "/tmp/\(trip)")])))
        await store.receive(\.uploads.directUploadStaged)
        let names = ["\(trip) (1)/a.jpg", "\(trip) (1)/Day 1/b.jpg", TestFile.bText]
        await store.receive(\.uploads.delegate.uploadRequested)
        await store.receive(.delegate(.tab(.uploadRequested(zip(files, names).map { file, name in
            PendingUpload(
                id: file.id,
                fileURL: file.fileURL,
                fileName: name,
                destination: TestFolder.inbox,
                size: 10
            )
        }))))
        #expect(reserved.value == [[TestFolder.inbox, trip]])
    }

    @Test("A dropped folder whose files are all over the maximum leaves no empty folder on the server")
    func aFolderOfRefusedFilesIsNotReserved() async {
        let name = "\(SampleName.documents)/a.jpg"
        let file = PickedFile(
            id: UUID(0),
            fileURL: URL(fileURLWithPath: "/tmp/\(name)"),
            fileName: name,
            size: 1_048_577
        )
        let store = TestStore(initialState: state(directoryPath: TestFolder.inbox)) {
            BrowseFeature()
        } withDependencies: {
            $0.uploadStaging = staging([file])
            $0.uploadDefaults.loadActive = { UploadDefaults(maxUploadMegabytes: 1) }
            $0.filesClient.reserveFolderUpload = { _, _, folder in
                Issue.record("no folder should be made")
                return folder
            }
        }

        await store.send(.uploads(.filesDropped([file.fileURL])))
        await store.receive(\.uploads.directUploadStaged)
        await store.receive(\.uploads.delegate.uploadRequested)
        await store.receive(.delegate(.tab(.uploadRequested(UploadedFolder.pending(
            [file],
            destination: TestFolder.inbox
        )))))
    }

    @Test("The upload keeps every file, renamed under the reserved folder, and loose files as they are")
    func reservedFolderRenamesOnlyThatFolder() {
        let file = picked("\(SampleName.documents)/Day 1/b.jpg", id: UUID(0))
        let loose = picked(TestFile.bText, id: UUID(1))
        let reserved = [SampleName.documents: "\(SampleName.documents) (1)"]
        #expect(UploadedFolder.renamed(file, reserved: reserved)
            .fileName == "\(SampleName.documents) (1)/Day 1/b.jpg")
        #expect(UploadedFolder.renamed(loose, reserved: reserved) == loose)
        #expect(UploadedFolder.root(of: TestFile.bText) == nil)
    }

    @Test
    func nothingStagedShowsTheStagingError() async {
        let store = TestStore(initialState: state(directoryPath: SampleName.documents)) {
            BrowseFeature()
        } withDependencies: {
            $0.uploadStaging = staging([])
        }

        await store.send(.uploads(.filesDropped([URL(fileURLWithPath: "/tmp/gone.jpg")])))
        await store.receive(\.uploads.directUploadStaged)
        await store.receive(.uploads(.delegate(.stagingFailed))) {
            $0.fileActionErrorMessage = L10n.Uploads.stagingFailed
            $0.toast.raise(.warning(L10n.Uploads.stagingFailed))
        }
    }
}
