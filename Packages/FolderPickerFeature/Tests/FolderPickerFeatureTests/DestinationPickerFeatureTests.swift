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
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.recentDestinations = { _ in [] }
            $0.filesClient.browse = { _, _ in
                BrowseResult(
                    items: [folder(SampleName.documents), file(TestFile.readmeText)],
                    access: access(),
                    path: ""
                )
            }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.foldersResponse.success) {
            finishLoad(&$0, folders: [folder(SampleName.documents)])
            $0.files = [file(TestFile.readmeText)]
        }
        await store.receive(\.recentsResponse)
        await store.receive(\.locationsResponse) { $0.locations = [folder(SampleName.documents)] }
    }

    @Test("A server that names one folder twice, in a listing or a search, shows it once")
    func aRepeatedFolderIsShownOnce() async {
        let store = TestStore(
            initialState: DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: SampleName.media)
        ) {
            DestinationPickerFeature()
        }
        let photos = folder(SampleName.photos, path: SampleName.media)
        let hit = summerFolderResult(path: TestPath.mediaPhotos2024)

        await store.send(.foldersResponse(.success(
            BrowseResult(items: [photos, photos], access: access(), path: SampleName.media)
        ))) { finishLoad(&$0, folders: [photos]) }
        await store.send(.searchResultsResponse(.success([hit, hit]), term: "")) {
            $0.searchPhase = .loaded
            $0.searchResults = [hit]
        }
    }

    @Test
    func uploadModeConfirmStaysDisabledUntilTheFolderReportsUploadAccess() {
        let atRoot = DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: "")
        #expect(atRoot.purpose == .upload)
        #expect(atRoot.canConfirm == false)

        var inFolder = DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: SampleName.documents)
        #expect(inFolder.directoryPath == SampleName.documents)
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
        var state = DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: SampleName.documents)
        state.directoryPath = TestPath.documentsReports
        state.currentAccess = FileAccess(
            canRead: true,
            canWrite: true,
            canUpload: true,
            canDelete: true,
            canShare: false,
            canDownload: true
        )

        let store = TestStore(initialState: state) { DestinationPickerFeature() }

        await store.send(.confirmButtonTapped)
        await store.receive(.delegate(.confirmed(destination: TestPath.documentsReports)))
    }

    @Test
    func drillingInTurnsCloseIntoBackAndBackStepsUpOneLevel() async {
        let store = TestStore(
            initialState: DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: "")
        ) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.browse = { _, path in
                BrowseResult(items: [folder(PickerConstants.childFolder, path: path)], access: access(), path: path)
            }
        }

        #expect(store.state.canNavigateBack == false)

        await store.send(.folderButtonTapped(folder(SampleName.documents))) {
            startLoading(&$0, at: SampleName.documents, history: [""])
        }
        await store.receive(\.foldersResponse.success) { finishLoadChild(&$0, of: SampleName.documents) }
        #expect(store.state.canNavigateBack == true)

        await store.send(.folderButtonTapped(folder(TestFolder.reports, path: SampleName.documents))) {
            startLoading(&$0, at: TestPath.documentsReports, history: ["", SampleName.documents])
        }
        await store.receive(\.foldersResponse.success) { finishLoadChild(&$0, of: TestPath.documentsReports) }

        await store.send(.backButtonTapped) { startLoading(&$0, at: SampleName.documents, history: [""]) }
        await store.receive(\.foldersResponse.success) { finishLoadChild(&$0, of: SampleName.documents) }

        await store.send(.backButtonTapped) { startLoading(&$0, at: "", history: []) }
        await store.receive(\.foldersResponse.success) { finishLoadChild(&$0, of: "") }
        #expect(store.state.canNavigateBack == false)
    }

    @Test
    func breadcrumbJumpTrimsTheBackTrailToThatFolder() async {
        var state = DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: "")
        state.directoryPath = "A/B/C"
        state.navigationHistory = ["", "A", TestPath.nestedLetters]

        let store = TestStore(initialState: state) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.browse = { _, _ in BrowseResult(items: [], access: access(), path: "") }
        }

        await store.send(.breadcrumbButtonTapped(path: "A")) {
            $0.directoryPath = "A"
            $0.navigationHistory = [""]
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
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.recentDestinations = { _ in [] }
            $0.filesClient.browse = { _, _ in throw FilesClientError.server(statusCode: 500) }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.foldersResponse.failure) {
            $0.phase = .failed(L10n.Browse.destinationPickerLoadFailed)
        }
        await store.receive(\.recentsResponse)
        await store.receive(\.locationsResponse)
        await store.send(.retryButtonTapped) { $0.phase = .loading }
        await store.receive(\.foldersResponse.failure) {
            $0.phase = .failed(L10n.Browse.destinationPickerLoadFailed)
        }
        await store.receive(\.recentsResponse)
        await store.receive(\.locationsResponse)
    }

    @Test
    func confirmTappedEmitsTheChosenDestination() async {
        var state = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        state.directoryPath = SampleName.documents
        state.currentAccess = FileAccess(
            canRead: true, canWrite: true, canUpload: true, canDelete: true, canShare: true, canDownload: true
        )

        let store = TestStore(initialState: state) { DestinationPickerFeature() }

        await store.send(.confirmButtonTapped)
        await store.receive(.delegate(.confirmed(destination: SampleName.documents)))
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
            items: [folder(SampleName.photos, path: SampleName.media)]
        )
        intoItself.directoryPath = TestPath.mediaPhotos2024
        #expect(intoItself.canConfirm == false)

        var ok = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        ok.directoryPath = SampleName.documents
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
            serverURL: serverURL, items: [file(TestFile.aText, path: TestPath.documentsReports)]
        )
        #expect(state.directoryPath == TestPath.documentsReports)
        // Confirming right here would be a no-op move into the item's own parent.
        #expect(state.canConfirm == false)
    }
}

extension DestinationPickerFeatureTests {
    @Test("Cancel tells the parent the picker was cancelled and changes nothing else")
    func cancelButtonReportsCancelled() async {
        let store = TestStore(initialState: DestinationPickerFeature.State(serverURL: serverURL, items: [])) {
            DestinationPickerFeature()
        }

        await store.send(.cancelButtonTapped)
        await store.receive(.delegate(.cancelled))
    }
}
