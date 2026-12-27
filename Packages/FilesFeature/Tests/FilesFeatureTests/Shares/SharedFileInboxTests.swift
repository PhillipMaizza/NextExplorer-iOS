import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSettings
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import ShareUploads
import Testing
import TestUtils

/// Files opened in the app from another app's share sheet: the inbox drains into an upload review
/// on the Browse tab's topmost screen.
@Suite(.isolatedDependencies)
@MainActor
struct SharedFileInboxTests {
    private enum Constants {
        static let scanName = TestFile.scannedPDF
        static let scansFolder = "Inbox/Scans"
    }

    private typealias Review = UploadReviewFeature.State

    private let serverURL = TestHost.serverURL
    private let user = User.jdoeFixture
    private let scan = URL(fileURLWithPath: "/tmp/Scan.pdf")
    private let receipt = URL(fileURLWithPath: "/tmp/Receipt.jpg")

    private nonisolated static func picked(_ name: String) -> PickedFile {
        PickedFile(id: TestID.uuid(), fileURL: URL(fileURLWithPath: "/tmp/\(name)"), fileName: name, size: 10)
    }

    private nonisolated static func staging(_ files: [PickedFile]) -> UploadStagingClient {
        UploadStagingClient(
            stageDocuments: { _ in
                AsyncStream<PickedFile> { continuation in
                    for file in files {
                        continuation.yield(file)
                    }
                    continuation.finish()
                }
            },
            stagePhotos: { _ in AsyncStream<PickedFile> { $0.finish() } },
            stageCameraCapture: { _ in nil },
            discard: { _ in },
            sweepStale: {}
        )
    }

    private func browseStore(
        directoryPath: String = SampleName.documents,
        title: String = SampleName.documents,
        state configure: (inout BrowseFeature.State) -> Void = { _ in },
        dependencies: (inout DependencyValues) -> Void
    ) -> TestStoreOf<BrowseFeature> {
        var state = BrowseFeature.State(serverURL: serverURL, directoryPath: directoryPath, title: title)
        configure(&state)
        return TestStore(initialState: state) {
            BrowseFeature()
        } withDependencies: {
            dependencies(&$0)
        }
    }

    /// Receives a batch of one file staged into the open review: counted as preparing, landing, then drained.
    private func receiveStaging(_ store: TestStoreOf<BrowseFeature>, _ file: PickedFile) async {
        await store.receive(\.uploads.uploadReview.presented.stage) { $0.uploads.uploadReview?.preparingCount = 1 }
        await store.receive(\.uploads.uploadReview.presented.filePrepared) {
            $0.uploads.uploadReview?.files = [file]
            $0.uploads.uploadReview?.preparingCount = 0
        }
        await store.receive(\.uploads.uploadReview.presented.stagingBatchFinished)
    }

    // MARK: Happy path

    @Test
    func sharedFilesDrainIntoAnUploadReviewOnTheBrowseTab() async {
        let file = Self.picked(Constants.scanName)
        var state = MainTabFeature.State(serverURL: serverURL, user: user)
        state.selectedTab = .settings
        state.$sharedFileInbox.withLock { $0 = [scan] }
        let store = TestStore(initialState: state) {
            MainTabFeature()
        } withDependencies: {
            $0.uploadStaging = Self.staging([file])
        }

        await store.send(.sharedFilesReceived) {
            $0.selectedTab = .browse
            $0.$sharedFileInbox.withLock { $0 = [] }
        }
        await store.receive(\.browse.receiveSharedFiles)
        await store.receive(\.browse.root.uploads.receiveSharedFiles)
        // Finder or Files hands over no folder, so they go to the review sheet.
        await store.receive(\.browse.root.uploads.delegate.reviewWanted)
        await store.receive(\.browse.root.uploads.reviewSharedFiles) {
            $0.browse.root.uploads.uploadReview = Review(serverURL: serverURL, startingDestination: "")
        }
        await store.receive(\.browse.root.uploads.uploadReview.presented.stage) {
            $0.browse.root.uploads.uploadReview?.preparingCount = 1
        }
        await store.receive(\.browse.root.uploads.uploadReview.presented.filePrepared) {
            $0.browse.root.uploads.uploadReview?.files = [file]
            $0.browse.root.uploads.uploadReview?.preparingCount = 0
        }
        await store.receive(\.browse.root.uploads.uploadReview.presented.stagingBatchFinished)
    }

    @Test
    func sharedFilesGoToTheTopmostPushedScreen() async {
        let file = Self.picked(Constants.scanName)
        var state = BrowseTabFeature.State(serverURL: serverURL)
        state.path.append(BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: SampleName.documents,
            title: SampleName.documents
        ))
        let store = TestStore(initialState: state) {
            BrowseTabFeature()
        } withDependencies: {
            $0.uploadStaging = Self.staging([file])
        }

        await store.send(.receiveSharedFiles([scan]))
        await store.receive(\.path[id: 0].uploads.receiveSharedFiles)
        await store.receive(\.path[id: 0].uploads.delegate.reviewWanted)
        await store.receive(\.path[id: 0].uploads.reviewSharedFiles) {
            $0.path[id: 0]?.uploads.uploadReview = Review(
                serverURL: serverURL,
                startingDestination: SampleName.documents
            )
        }
        await store.receive(\.path[id: 0].uploads.uploadReview.presented.stage) {
            $0.path[id: 0]?.uploads.uploadReview?.preparingCount = 1
        }
        await store.receive(\.path[id: 0].uploads.uploadReview.presented.filePrepared) {
            $0.path[id: 0]?.uploads.uploadReview?.files = [file]
            $0.path[id: 0]?.uploads.uploadReview?.preparingCount = 0
        }
        await store.receive(\.path[id: 0].uploads.uploadReview.presented.stagingBatchFinished)
        #expect(store.state.root.uploads.uploadReview == nil)
    }

    @Test
    func moreSharedFilesJoinTheReviewAlreadyOpen() async {
        let file = Self.picked("Receipt.jpg")
        let store = browseStore(
            state: { $0.uploads.uploadReview = Review(serverURL: serverURL, startingDestination: SampleName.documents)
            },
            dependencies: { $0.uploadStaging = Self.staging([file]) }
        )

        await store.send(.uploads(.receiveSharedFiles([receipt])))
        await receiveStaging(store, file)
    }

    // MARK: Edge cases

    @Test
    func anEmptyInboxDoesNothing() async {
        let store = TestStore(initialState: MainTabFeature.State(serverURL: serverURL, user: user)) {
            MainTabFeature()
        }

        await store.send(.sharedFilesReceived)
    }

    @Test
    func anOpenPreviewClosesBeforeTheReviewOpens() async {
        let file = Self.picked(Constants.scanName)
        let store = browseStore(
            directoryPath: "",
            title: "Browse",
            state: { $0.preview.previewItem = FileItem(
                name: TestFile.capitalNotesText,
                path: "",
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            ) },
            dependencies: { $0.uploadStaging = Self.staging([file]) }
        )

        await store.send(.uploads(.receiveSharedFiles([scan])))
        await store.receive(.uploads(.delegate(.reviewWanted([scan], startingAt: nil))))
        await store.receive(\.previewDismissed)
        await store.receive(\.uploads.reviewSharedFiles) {
            $0.uploads.uploadReview = Review(serverURL: serverURL, startingDestination: "")
        }
        await store.receive(\.preview.dismissed) { $0.preview.previewItem = nil }
        await store.receive(\.uploads.uploadReview.presented.stage) { $0.uploads.uploadReview?.preparingCount = 1 }
        await store.receive(\.preview.delegate.closed)
        await store.receive(.delegate(.previewClosed))
        await store.receive(\.uploads.uploadReview.presented.filePrepared) {
            $0.uploads.uploadReview?.files = [file]
            $0.uploads.uploadReview?.preparingCount = 0
        }
        await store.receive(\.uploads.uploadReview.presented.stagingBatchFinished)
    }

    // MARK: Settings > Shared Files

    struct DefaultFolderCase: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let defaults: [String: UploadDefaults]
        let activeAccountID: String
        let destination: String
    }

    @Test(
        "The review starts in the default folder of the signed in account only",
        arguments: [
            DefaultFolderCase(
                testDescription: "the account's own folder",
                defaults: [TestAccountID.opaque: UploadDefaults(folderPath: Constants.scansFolder)],
                activeAccountID: TestAccountID.opaque,
                destination: Constants.scansFolder
            ),
            DefaultFolderCase(
                testDescription: "another account's folder",
                defaults: [
                    TestUser.someoneElse: UploadDefaults(folderPath: "Theirs", shouldUploadWithoutAsking: true),
                ],
                activeAccountID: "me",
                destination: SampleName.documents
            ),
        ]
    )
    func theReviewStartsInTheRightFolder(testCase: DefaultFolderCase) async {
        let file = Self.picked(Constants.scanName)
        let store = browseStore {
            $0.uploadStaging = Self.staging([file])
            $0.uploadDefaults = .inMemory(testCase.defaults, activeAccountID: testCase.activeAccountID)
        }

        await store.send(.uploads(.receiveSharedFiles([scan])))
        await store.receive(\.uploads.delegate.reviewWanted)
        await store.receive(\.uploads.reviewSharedFiles) {
            $0.uploads.uploadReview = Review(serverURL: serverURL, startingDestination: testCase.destination)
        }
        await receiveStaging(store, file)
    }

    @Test
    func uploadWithoutAskingSkipsTheReview() async {
        let file = Self.picked(Constants.scanName)
        let store = browseStore {
            $0.uploadStaging = Self.staging([file])
            $0.uploadDefaults = .inMemory(
                [TestAccountID.opaque: UploadDefaults(
                    folderPath: Constants.scansFolder,
                    shouldUploadWithoutAsking: true
                )],
                activeAccountID: TestAccountID.opaque
            )
        }

        await store.send(.uploads(.receiveSharedFiles([scan])))
        await store.receive(\.uploads.directUploadStaged)
        await store.receive(\.uploads.delegate.uploadRequested)
        await store.receive(.delegate(.tab(.uploadRequested([
            PendingUpload(
                id: file.id,
                fileURL: file.fileURL,
                fileName: Constants.scanName,
                destination: Constants.scansFolder,
                size: file.size
            ),
        ]))))
        #expect(store.state.uploads.uploadReview == nil)
    }

    @Test
    func uploadWithoutAskingReportsAnErrorWhenNothingCouldBeStaged() async {
        let store = browseStore {
            $0.uploadStaging = Self.staging([])
            $0.uploadDefaults = .inMemory(
                [TestAccountID.opaque: UploadDefaults(
                    folderPath: Constants.scansFolder,
                    shouldUploadWithoutAsking: true
                )],
                activeAccountID: TestAccountID.opaque
            )
        }

        await store.send(.uploads(.receiveSharedFiles([scan])))
        await store.receive(\.uploads.directUploadStaged)
        await store.receive(.uploads(.delegate(.stagingFailed))) {
            $0.fileActionErrorMessage = L10n.Uploads.stagingFailed
            $0.toast.raise(.warning(L10n.Uploads.stagingFailed))
        }
        #expect(store.state.uploads.uploadReview == nil)
    }
}
