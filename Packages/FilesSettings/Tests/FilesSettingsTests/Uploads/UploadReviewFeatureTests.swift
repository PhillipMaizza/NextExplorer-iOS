import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import FilesSupport
import FilesSupportTestSupport
import FolderPickerFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UploadReviewFeatureTests {
    typealias Store = TestStoreOf<UploadReviewFeature>
    typealias State = UploadReviewFeature.State

    let serverURL = SettingsTestSupport.serverURL
    let discarded = LockIsolated<[URL]>([])
    let stagedDocuments = LockIsolated<[[URL]]>([])
    let stagedCameraURLs = LockIsolated<[URL]>([])

    nonisolated func file(_ name: String, id: Int, size: Int64) -> PickedFile {
        PickedFile(id: UUID(id), fileURL: URL(fileURLWithPath: "/staging/\(name)"), fileName: name, size: size)
    }

    func state(
        files: [PickedFile] = [],
        destination: String = TestFolder.inbox,
        preparingCount: Int = 0
    ) -> State {
        State(serverURL: serverURL, files: files, startingDestination: destination, preparingCount: preparingCount)
    }

    /// A staging client whose document staging streams `documents` back in order, whose camera
    /// staging answers `camera`, and which records what it was asked to stage and discard.
    func makeStore(
        _ state: State,
        documents: [PickedFile] = [],
        camera: PickedFile? = nil
    ) -> Store {
        let discarded = discarded
        let stagedDocuments = stagedDocuments
        let stagedCameraURLs = stagedCameraURLs
        return TestStore(initialState: state) {
            UploadReviewFeature()
        } withDependencies: {
            $0.uploadStaging = UploadStagingClient(
                stageDocuments: { urls in
                    stagedDocuments.withValue { $0.append(urls) }
                    return AsyncStream<PickedFile> { continuation in
                        for file in documents {
                            continuation.yield(file)
                        }
                        continuation.finish()
                    }
                },
                stagePhotos: { _ in AsyncStream<PickedFile> { $0.finish() } },
                stageCameraCapture: { url in
                    stagedCameraURLs.withValue { $0.append(url) }
                    return camera
                },
                discard: { urls in discarded.withValue { $0.append(contentsOf: urls) } },
                sweepStale: {}
            )
        }
    }

    // MARK: Totals and the upload gate

    struct GateCase: Sendable {
        let fileSizes: [Int64]
        let destination: String
        let preparingCount: Int
        let canUpload: Bool
        let totalSize: Int64
        let totalCount: Int
    }

    @Test(
        "Upload needs files, a destination, and nothing still preparing",
        arguments: [
            GateCase(
                fileSizes: [100, 25],
                destination: SampleName.documents,
                preparingCount: 0,
                canUpload: true,
                totalSize: 125,
                totalCount: 2
            ),
            GateCase(
                fileSizes: [100, 25],
                destination: "",
                preparingCount: 0,
                canUpload: false,
                totalSize: 125,
                totalCount: 2
            ),
            GateCase(
                fileSizes: [100],
                destination: SampleName.documents,
                preparingCount: 1,
                canUpload: false,
                totalSize: 100,
                totalCount: 2
            ),
            GateCase(
                fileSizes: [],
                destination: SampleName.documents,
                preparingCount: 0,
                canUpload: false,
                totalSize: 0,
                totalCount: 0
            ),
            GateCase(
                fileSizes: [],
                destination: SampleName.documents,
                preparingCount: 3,
                canUpload: false,
                totalSize: 0,
                totalCount: 3
            ),
        ]
    )
    func totalsAndUploadGate(_ testCase: GateCase) {
        let files = testCase.fileSizes.enumerated().map { file("f\($0.offset)", id: $0.offset, size: $0.element) }
        let sheet = state(files: files, destination: testCase.destination, preparingCount: testCase.preparingCount)

        #expect(sheet.canUpload == testCase.canUpload)
        #expect(sheet.totalSize == testCase.totalSize)
        #expect(sheet.totalCount == testCase.totalCount)
        #expect(sheet.hasDestination == !testCase.destination.isEmpty)
    }

    // MARK: Destination

    @Test
    func pickingAFolderSetsTheDestinationAndPopsThePicker() async {
        let store = makeStore(state(files: [file(TestFile.aPhoto, id: 0, size: 1)], destination: ""))

        await store.send(.pathButtonTapped) {
            $0.folderPicker = DestinationPickerFeature.State(
                serverURL: serverURL,
                uploadStartingAt: "",
                files: [file(TestFile.aPhoto, id: 0, size: 1).pickerItem]
            )
        }
        await store.send(.folderPicker(.presented(.delegate(.confirmed(destination: "Documents/Trips"))))) {
            $0.destination = "Documents/Trips"
        }
        await store.receive(\.folderPicker.dismiss) { $0.folderPicker = nil }
        #expect(store.state.canUpload)
    }

    @Test(arguments: [true, false])
    func cameraRequestResolvesPermissionIntoThePicker(isGranted: Bool) async {
        let store = makeStore(state())
        store.dependencies.cameraAccess = CameraAccessClient(resolve: { isGranted })

        await store.send(.pickerChanged(.cameraRequested))
        await store.receive(\.pickerChanged) {
            $0.picker = isGranted ? .camera : .cameraDenied
        }
    }

    @Test
    func cancellingTheFolderPickerKeepsTheDestination() async {
        let store = makeStore(state(files: [file(TestFile.aPhoto, id: 0, size: 1)], destination: TestFolder.inbox))

        await store.send(.pathButtonTapped) {
            $0.folderPicker = DestinationPickerFeature.State(
                serverURL: serverURL,
                uploadStartingAt: TestFolder.inbox,
                files: [file(TestFile.aPhoto, id: 0, size: 1).pickerItem]
            )
        }
        await store.send(.folderPicker(.presented(.delegate(.cancelled))))
        await store.receive(\.folderPicker.dismiss) { $0.folderPicker = nil }
        #expect(store.state.destination == TestFolder.inbox)
    }

    @Test("A file that finishes staging while the folder picker is open joins the stack in its header")
    func filesPreparedWhileThePickerIsOpenJoinItsStack() async {
        let store = makeStore(state(files: [], destination: ""))
        let photo = file(TestFile.aPhoto, id: 0, size: 1)

        await store.send(.pathButtonTapped) {
            $0.folderPicker = DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: "", files: [])
        }
        await store.send(.filePrepared(photo)) {
            $0.files.append(photo)
            $0.folderPicker?.items = [photo.pickerItem]
        }
    }

    @Test("Two files with the same name stay two tiles: the picker items are keyed by the staged file")
    func pickerItemsOfSameNamedFilesStayDistinct() {
        let first = file(TestFile.aPhoto, id: 0, size: 1)
        let second = file(TestFile.aPhoto, id: 1, size: 1)
        #expect(first.pickerItem.id != second.pickerItem.id)
        #expect(first.pickerItem.kind == TestKind.photo)
        #expect(PickedFile(fileURL: first.fileURL, fileName: "README", size: 1).pickerItem.kind == FileItem.unknownKind)
    }

    // MARK: Upload

    @Test
    func uploadConfirmsWithFilesAndDestination() async {
        let files = [file(TestFile.aPhoto, id: 0, size: 1), file(TestFile.bText, id: 1, size: 2)]
        let store = makeStore(state(files: files, destination: TestFolder.inbox))

        await store.send(.uploadButtonTapped)
        await store.receive(.delegate(.confirmed(files: files, destination: TestFolder.inbox)))
    }

    @Test(
        "Upload does nothing without a destination or while files are still preparing",
        arguments: [("", 0), (TestFolder.inbox, 1)]
    )
    func uploadIsGuarded(destination: String, preparingCount: Int) async {
        let store = makeStore(state(
            files: [file(TestFile.aPhoto, id: 0, size: 1)],
            destination: destination,
            preparingCount: preparingCount
        ))

        await store.send(.uploadButtonTapped)
    }

    // MARK: Staging

    @Test
    func stagingStreamsFilesInAndUnlocksUploadWhenDone() async {
        let a = file(TestFile.aPhoto, id: 0, size: 10)
        let b = file(TestFile.bText, id: 1, size: 5)
        let urls = [URL(fileURLWithPath: TestPath.pickedAPhoto), URL(fileURLWithPath: TestPath.pickedBText)]
        let store = makeStore(state(), documents: [a, b])

        await store.send(.stage(.documents(urls))) { $0.preparingCount = 2 }
        #expect(!store.state.canUpload)

        await store.receive(\.filePrepared) {
            $0.files = [a]
            $0.preparingCount = 1
        }
        await store.receive(\.filePrepared) {
            $0.files = [a, b]
            $0.preparingCount = 0
        }
        await store.receive(.stagingBatchFinished(requested: 2, staged: 2))
        #expect(store.state.canUpload)
        #expect(store.state.totalSize == 15)
        #expect(stagedDocuments.value == [urls])
    }

    @Test
    func addingMoreWhilePreparingAccumulates() async {
        let a = file(TestFile.aPhoto, id: 0, size: 10)
        let b = file(TestFile.bText, id: 1, size: 5)
        let store = makeStore(state(files: [a]), documents: [b])
        #expect(store.state.canUpload)

        await store.send(.stage(.documents([URL(fileURLWithPath: TestPath.pickedBText)]))) { $0.preparingCount = 1 }
        #expect(!store.state.canUpload)

        await store.receive(\.filePrepared) {
            $0.files = [a, b]
            $0.preparingCount = 0
        }
        await store.receive(.stagingBatchFinished(requested: 1, staged: 1))
        #expect(store.state.canUpload)
        #expect(store.state.totalSize == 15)
    }

    @Test
    func aCameraCaptureIsStagedAsOneFile() async {
        let capture = file("capture.jpg", id: 0, size: 7)
        let url = URL(fileURLWithPath: "/camera/capture.jpg")
        let store = makeStore(state(), camera: capture)

        await store.send(.stage(.camera(url))) { $0.preparingCount = 1 }
        await store.receive(\.filePrepared) {
            $0.files = [capture]
            $0.preparingCount = 0
        }
        await store.receive(.stagingBatchFinished(requested: 1, staged: 1))
        #expect(stagedCameraURLs.value == [url])
    }

    @Test
    func aCameraCaptureThatCannotBeStagedKeepsTheSheetWithAnError() async {
        let store = makeStore(state(), camera: nil)

        await store.send(.stage(.camera(URL(fileURLWithPath: "/camera/capture.jpg")))) { $0.preparingCount = 1 }
        await store.receive(.stagingBatchFinished(requested: 1, staged: 0)) {
            $0.preparingCount = 0
            $0.skippedCount = 1
            $0.staging = .failed
        }
    }

    @Test
    func stagingNothingWithNoFilesKeepsTheSheetWithAnError() async {
        let store = makeStore(state(), documents: [])

        await store.send(.stage(.documents([URL(fileURLWithPath: TestPath.pickedAPhoto)]))) { $0.preparingCount = 1 }
        await store.receive(.stagingBatchFinished(requested: 1, staged: 0)) {
            $0.preparingCount = 0
            $0.skippedCount = 1
            $0.staging = .failed
        }
        #expect(!store.state.canUpload)
    }

    @Test
    func aPartiallyStagedBatchCountsTheSkippedFilesAndStillUnlocksUpload() async {
        let a = file(TestFile.aPhoto, id: 0, size: 10)
        let b = file(TestFile.bText, id: 1, size: 5)
        let urls = (0 ..< 3).map { URL(fileURLWithPath: "/picked/\($0)") }
        let store = makeStore(state(), documents: [a, b])

        await store.send(.stage(.documents(urls))) { $0.preparingCount = 3 }
        await store.receive(\.filePrepared) {
            $0.files = [a]
            $0.preparingCount = 2
        }
        await store.receive(\.filePrepared) {
            $0.files = [a, b]
            $0.preparingCount = 1
        }
        await store.receive(.stagingBatchFinished(requested: 3, staged: 2)) {
            $0.skippedCount = 1
            $0.preparingCount = 0
        }
        #expect(store.state.canUpload)
        #expect(store.state.staging == .idle)
    }

    // MARK: Closing

    // MARK: Removing files
}
