import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct DestinationPickerFeatureTests: DestinationPickerTestHelpers {
    @Test
    func onAppearLoadsFoldersOnlyDroppingFiles() async {
        let store = TestStore(
            initialState: DestinationPickerFeature.State(
                serverURL: serverURL,
                items: [file(TestFile.aText, path: TestFolder.inbox)]
            )
        ) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.recentDestinations = { _ in [] }
            $0.filesClient.browse = { _, _ in
                BrowseResult(items: [folder(TestFolder.documents), file("readme.txt")], access: access(), path: "")
            }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.foldersResponse.success) {
            finishLoad(&$0, folders: [folder(TestFolder.documents)])
            $0.files = [file("readme.txt")]
        }
        await store.receive(\.recentsResponse)
        await store.receive(\.locationsResponse) { $0.locations = [folder(TestFolder.documents)] }
    }

    @Test
    func uploadModeConfirmStaysDisabledUntilTheFolderReportsUploadAccess() {
        let atRoot = DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: "")
        #expect(atRoot.purpose == .upload)
        #expect(atRoot.canConfirm == false)

        var inFolder = DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: TestFolder.documents)
        #expect(inFolder.directoryPath == TestFolder.documents)
        #expect(inFolder.canConfirm == false) // access not loaded yet

        inFolder.currentAccess = FileAccess(
            canRead: true,
            canWrite: true,
            canUpload: true,
            canDelete: true,
            canShare: false,
            canDownload: true
        )
        #expect(inFolder.canConfirm == true)

        inFolder.currentAccess = FileAccess(
            canRead: true,
            canWrite: true,
            canUpload: false,
            canDelete: true,
            canShare: false,
            canDownload: true
        )
        #expect(inFolder.canConfirm == false)
    }

    @Test
    func uploadModeConfirmEmitsTheChosenDestination() async {
        var state = DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: TestFolder.documents)
        state.directoryPath = PickerConstants.documentsReports
        state.currentAccess = FileAccess(
            canRead: true,
            canWrite: true,
            canUpload: true,
            canDelete: true,
            canShare: false,
            canDownload: true
        )

        let store = TestStore(initialState: state) { DestinationPickerFeature() }

        await store.send(.confirmTapped)
        await store.receive(.delegate(.confirmed(destination: PickerConstants.documentsReports)))
    }

    @Test
    func folderTappedDrillsIntoTheChild() async {
        let store = TestStore(
            initialState: DestinationPickerFeature.State(
                serverURL: serverURL,
                items: [file(TestFile.aText, path: TestFolder.inbox)]
            )
        ) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.recentDestinations = { _ in [] }
            $0.filesClient.browse = { _, path in
                BrowseResult(
                    items: path == TestFolder.documents
                        ? [folder(PickerConstants.workFolder, path: TestFolder.documents)]
                        : [folder(TestFolder.documents)],
                    access: access(), path: path
                )
            }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: [folder(TestFolder.documents)]) }
        await store.receive(\.recentsResponse)
        await store.receive(\.locationsResponse) { $0.locations = [folder(TestFolder.documents)] }
        await store.send(.folderTapped(folder(TestFolder.documents))) {
            $0.directoryPath = TestFolder.documents
            $0.navigationHistory = [TestFolder.inbox]
            $0.phase = .loading
            $0.currentAccess = nil
        }
        await store.receive(\.foldersResponse.success) {
            finishLoad(&$0, folders: [folder(PickerConstants.workFolder, path: TestFolder.documents)])
        }
    }

    @Test
    func drillingInTurnsCloseIntoBackAndBackStepsUpOneLevel() async {
        let store = TestStore(
            initialState: DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: "")
        ) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.browse = { _, path in
                BrowseResult(items: [folder(PickerConstants.childFolder, path: path)], access: access(), path: path)
            }
        }

        #expect(store.state.canNavigateBack == false)

        await store.send(.folderTapped(folder(TestFolder.documents))) {
            startLoading(&$0, at: TestFolder.documents, history: [""])
        }
        await store.receive(\.foldersResponse.success) { finishLoadChild(&$0, of: TestFolder.documents) }
        #expect(store.state.canNavigateBack == true)

        await store.send(.folderTapped(folder(TestFolder.reports, path: TestFolder.documents))) {
            startLoading(&$0, at: PickerConstants.documentsReports, history: ["", TestFolder.documents])
        }
        await store.receive(\.foldersResponse.success) { finishLoadChild(&$0, of: PickerConstants.documentsReports) }

        await store.send(.backTapped) { startLoading(&$0, at: TestFolder.documents, history: [""]) }
        await store.receive(\.foldersResponse.success) { finishLoadChild(&$0, of: TestFolder.documents) }

        await store.send(.backTapped) { startLoading(&$0, at: "", history: []) }
        await store.receive(\.foldersResponse.success) { finishLoadChild(&$0, of: "") }
        #expect(store.state.canNavigateBack == false)
    }

    @Test
    func breadcrumbJumpTrimsTheBackTrailToThatFolder() async {
        var state = DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: "")
        state.directoryPath = "A/B/C"
        state.navigationHistory = ["", "A", "A/B"]

        let store = TestStore(initialState: state) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.browse = { _, _ in BrowseResult(items: [], access: access(), path: "") }
        }

        await store.send(.breadcrumbTapped(path: "A")) {
            $0.directoryPath = "A"
            $0.navigationHistory = [""]
            $0.phase = .loading
            $0.currentAccess = nil
        }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
    }

    @Test
    func breadcrumbTappedJumpsStraightToThatPath() async {
        var state = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        state.directoryPath = TestPath.documentsWork

        let store = TestStore(initialState: state) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.browse = { _, _ in BrowseResult(items: [], access: access(), path: "") }
        }

        await store.send(.breadcrumbTapped(path: TestFolder.documents)) {
            $0.directoryPath = TestFolder.documents
            $0.phase = .loading
            $0.currentAccess = nil
        }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
    }

    @Test
    func loadFailureSurfacesAReadableErrorAndRetryReloads() async {
        let store = TestStore(
            initialState: DestinationPickerFeature.State(
                serverURL: serverURL,
                items: [file(TestFile.aText, path: TestFolder.inbox)]
            )
        ) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.recentDestinations = { _ in [] }
            $0.filesClient.browse = { _, _ in throw FilesClientError.server(statusCode: 500) }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.foldersResponse.failure) {
            $0.phase = .failed(L10n.Browse.destinationPickerLoadFailed)
        }
        await store.receive(\.recentsResponse)
        await store.receive(\.locationsResponse)
        await store.send(.retryTapped) { $0.phase = .loading }
        await store.receive(\.foldersResponse.failure) {
            $0.phase = .failed(L10n.Browse.destinationPickerLoadFailed)
        }
    }

    @Test
    func confirmTappedEmitsTheChosenDestination() async {
        var state = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        state.directoryPath = TestFolder.documents
        state.currentAccess = FileAccess(
            canRead: true, canWrite: true, canUpload: true, canDelete: true, canShare: true, canDownload: true
        )

        let store = TestStore(initialState: state) { DestinationPickerFeature() }

        await store.send(.confirmTapped)
        await store.receive(.delegate(.confirmed(destination: TestFolder.documents)))
    }

    @Test
    func confirmIsBlockedIntoTheItemsOwnParentAndIntoItself() {
        var parent = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        parent.directoryPath = TestFolder.inbox
        #expect(parent.canConfirm == false)

        var intoItself = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [folder(TestFolder.photos, path: TestFolder.media)]
        )
        intoItself.directoryPath = TestPath.mediaPhotos2024
        #expect(intoItself.canConfirm == false)

        var ok = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        ok.directoryPath = TestFolder.documents
        ok.currentAccess = FileAccess(
            canRead: true, canWrite: true, canUpload: true, canDelete: true, canShare: true, canDownload: true
        )
        #expect(ok.canConfirm == true)

        ok.currentAccess = FileAccess(
            canRead: true, canWrite: true, canUpload: false, canDelete: true, canShare: true, canDownload: true
        )
        #expect(ok.canConfirm == false)
    }

    @Test
    func rootIsNeverAValidDestination() {
        let state = DestinationPickerFeature.State(serverURL: serverURL, items: [file(TestFile.aText, path: "")])
        #expect(state.directoryPath == "")
        #expect(state.canConfirm == false)
    }

    @Test
    func opensInTheFolderTheItemsAlreadyLiveIn() {
        let state = DestinationPickerFeature.State(
            serverURL: serverURL, items: [file(TestFile.aText, path: PickerConstants.documentsReports)]
        )
        #expect(state.directoryPath == PickerConstants.documentsReports)
        // Confirming right here would be a no-op move into the item's own parent.
        #expect(state.canConfirm == false)
    }
}
