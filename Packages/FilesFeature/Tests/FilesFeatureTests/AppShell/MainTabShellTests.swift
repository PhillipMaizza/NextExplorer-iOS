import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesSettings
import FilesSupport
import FilesSupportTestSupport
@testable import FilesTransfers
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabShellTests: MainTabTestSupport {
    @Test("The first activation only records its time; later ones sync, a Mac only after the pause")
    func activationsSyncAfterThePause() async {
        let now = LockIsolated(MockDate.date)
        let (features, listing) = (AsyncGate(), AsyncGate())
        let store = makeStore {
            $0.date = DateGenerator { now.value }
            $0.connectivity = ConnectivityClient(isOnline: { false }, events: { AsyncStream { $0.finish() } })
            $0.filesClient = FilesClient.previewValue
            $0.filesClient.serverFeatures = { serverURL in
                try await features.wait()
                return try await FilesClient.previewValue.serverFeatures(serverURL)
            }
            $0.filesClient.browse = { _, path in
                try await listing.wait()
                return BrowseResult(items: [], access: BrowseTestSupport.fullAccess, path: path)
            }
        }

        await store.send(.session(.sceneBecameActive)) { $0.session.lastActiveSync = MockDate.date }
        #if os(macOS)
            now.setValue(MockDate.date.addingTimeInterval(SessionLifecycleFeature.macActiveSyncInterval - 1))
            await store.send(.session(.sceneBecameActive))
            #expect(store.state.session.lastActiveSync == MockDate.date)
        #endif
        let later = MockDate.date.addingTimeInterval(SessionLifecycleFeature.macActiveSyncInterval)
        now.setValue(later)
        await store.send(.session(.sceneBecameActive)) { $0.session.lastActiveSync = later }
        await store.receive(\.session.delegate.becameActive)
        await store.receive(\.browse.pathStackRefreshRequested)
        await store.receive(\.sharedBrowse.pathStackRefreshRequested)
        await store.receive(\.favorites.stack.refreshAllRequested)
        await store.receive(\.uploads.appResumed)
        await store.receive(\.settings.preferences.loadPreferences)
        await store.receive(\.offline.autoSync)
        await store.receive(\.browse.root.refreshButtonTapped) { $0.browse.root.phase = .loading }
        await store.receive(\.settings.preferences.preferencesResponse) {
            $0.settings.filePreferences.preferencesPhase = .loaded
        }
        features.open()
        await store.receive(\.browse.root.serverFeaturesResponse) { $0.browse.root.serverFeatures = .userVolumes }
        await store.receive(\.browse.root.folderSizes.modeAdopted)
        listing.open()
        await receiveRootListing(store)
    }

    private func receiveRootListing(_ store: TestStoreOf<MainTabFeature>) async {
        await store.receive(\.browse.root.itemsResponse) {
            $0.browse.root.phase = .loaded
            $0.browse.root.access = BrowseTestSupport.fullAccess
        }
        await store.receive(\.browse.root.offline.availabilityRequested)
        await store.receive(\.browse.root.delegate.listingAnswered)
        await store.receive(\.browse.root.favoritesResponse) {
            $0.browse.root.favoritePaths = [SampleName.documents]
            $0.browse.root.hasLoadedFavorites = true
        }
    }

    @Test("A closed transfer toast stays closed until its queue changes or Show All opens it")
    func closedTransferToastsComeBack() async {
        let store = makeStore()

        await store.send(.transfers(.transferToastClosed(.uploads))) { $0.transfers.closedTransfers = [.uploads] }
        await store.send(.transfers(.transferToastClosed(.downloads))) { $0.transfers.closedTransfers = [
            .uploads,
            .downloads,
        ] }
        await store.send(.transfers(.transferToastShowAllButtonTapped(.uploads))) {
            $0.transfers.closedTransfers = [.downloads]
            $0.transfers.transferSheet = .uploads
        }
        await store.send(.offline(.prepared(fileCount: 2))) {
            $0.$offlineProgress.withLock {
                $0.phase = .downloading
                $0.filesTotal = 2
                $0.downloadStartedAt = MockDate.date
            }
        }
        await store.receive(\.offline.delegate.runChanged)
        await store.receive(\.transfers.queueActivityChanged) { $0.transfers.closedTransfers = [] }
        await store.receive(\.offlineManage.onAppear) { $0.offlineManage.phase = .loaded }
        await store.receive(\.offlineManage.usagesLoaded)
    }

    @Test("The offline activity shows as soon as a run is downloading and hides when it ends")
    func offlineActivityFollowsTheRun() async {
        let store = makeStore()

        await store.send(.offline(.prepared(fileCount: 2))) {
            $0.$offlineProgress.withLock {
                $0.phase = .downloading
                $0.filesTotal = 2
                $0.downloadStartedAt = MockDate.date
            }
        }
        await store.receive(\.offline.delegate.runChanged)
        await store.receive(\.transfers.queueActivityChanged)
        await store.receive(\.offlineManage.onAppear) { $0.offlineManage.phase = .loaded }
        await store.receive(\.offlineManage.usagesLoaded)
        #expect(store.state.showsDownloadActivity)

        await store.send(.offline(.completed)) {
            $0.$offlineProgress.withLock { $0.phase = .completed }
        }
        await store.receive(\.offline.delegate.runChanged)
        await store.receive(\.transfers.queueActivityChanged)
        await store.receive(\.offlineManage.onAppear)
        await store.receive(\.offlineManage.usagesLoaded)
        #expect(!store.state.showsDownloadActivity)
    }

    @Test("A run that is not downloading shows no offline activity", arguments: [
        OfflineDownloadProgress.Phase.idle, .completed, .waitingForNetwork,
    ])
    func quietPhasesShowNoActivity(phase: OfflineDownloadProgress.Phase) {
        let state = makeState {
            $0.$offlineProgress.withLock { $0.phase = phase }
        }
        #expect(!state.showsDownloadActivity)
    }

    @Test("A failed run shows the activity without waiting")
    func failedRunShowsActivity() {
        let state = makeState { $0.$offlineProgress.withLock { $0.phase = .failed(TestFailure.lostConnection) } }
        #expect(state.showsDownloadActivity)
    }

    #if os(macOS)
        @Test("A drained upload queue posts one notification naming what it finished")
        func drainedUploadsNotify() async {
            let posted = LockIsolated<[String]>([])
            let finished = UploadsFeature.UploadJob(
                id: UUID(0), fileURL: URL(fileURLWithPath: TestPath.tmpAText), fileName: TestFile.aText,
                destination: TestFolder.inbox, progress: 1, status: .completed
            )
            let running = UploadsFeature.UploadJob(
                id: UUID(1), fileURL: URL(fileURLWithPath: TestPath.tmpAText), fileName: TestFile.aText,
                destination: TestFolder.inbox, progress: 0.5, status: .running
            )
            let store = makeStore(makeState { $0.uploads.jobs = [finished, running] }) {
                $0.transferNotifications = TransferNotificationClient(
                    requestAuthorization: {},
                    post: { title, body in posted.withValue { $0.append("\(title)|\(body)") } }
                )
            }

            await store.send(.uploads(.cancelJobButtonTapped(id: UUID(1)))) { $0.uploads.jobs = [finished] }
            await store.receive(\.uploads.startNextIfIdle)
            await store.receive(\.uploads.delegate)
            await store.receive(\.transfers.queueActivityChanged)
            await store.receive(\.transfers.uploadsFinished) {
                $0.transfers.uploadToast = TransfersFeature.UploadToast(
                    message: L10n.Uploads.complete,
                    openDestination: TestFolder.inbox
                )
            }
            await store.receive(\.browse.refreshDirectory)
            await store.receive(\.sharedBrowse.refreshDirectory)
            await store.receive(\.favorites.stack.refreshRequested)
            await store.receive(\.offline.uploadsLanded)
            await store.finish()
            #expect(posted.value == ["\(L10n.Uploads.notifyDone)|\(L10n.Uploads.notifyBody(1))"])
        }

        @Test("A queue that finishes nothing posts nothing")
        func emptyDrainStaysQuiet() async {
            let posted = LockIsolated(0)
            let running = UploadsFeature.UploadJob(
                id: UUID(1), fileURL: URL(fileURLWithPath: TestPath.tmpAText), fileName: TestFile.aText,
                destination: TestFolder.inbox, progress: 0.5, status: .running
            )
            let store = makeStore(makeState { $0.uploads.jobs = [running] }) {
                $0.transferNotifications = TransferNotificationClient(
                    requestAuthorization: {},
                    post: { _, _ in posted.withValue { $0 += 1 } }
                )
            }

            await store.send(.uploads(.cancelJobButtonTapped(id: UUID(1)))) { $0.uploads.jobs = [] }
            await store.receive(\.uploads.startNextIfIdle)
            await store.receive(\.uploads.delegate.queueEmptied)
            await store.receive(\.transfers.queueActivityChanged)
            await store.receive(\.transfers.queueEmptied)
            await store.finish()
            #expect(posted.value == 0)
        }

        @Test("Show in Finder reveals the file the last save wrote")
        func savedDownloadReveal() async {
            let revealed = LockIsolated<[URL]>([])
            let saved = URL(fileURLWithPath: TestPath.tmpAText)
            let store = makeStore(makeState { $0.transfers.lastSavedDownloadURL = saved }) {
                $0.finder = FinderClient(reveal: { url in revealed.withValue { $0.append(url) } })
            }

            await store.send(.transfers(.savedDownloadRevealButtonTapped))
            await store.finish()
            #expect(revealed.value == [saved])
        }

        @Test("A double click on the title bar goes to the window")
        func titleBarDoubleClick() async {
            let clicks = LockIsolated(0)
            let store = makeStore {
                $0.window = WindowClient(titleBarDoubleClicked: { clicks.withValue { $0 += 1 } })
            }

            await store.send(.titleBarDoubleClicked)
            await store.finish()
            #expect(clicks.value == 1)
        }

    #endif

    @Test("Opening the shell drains files shared in before it mounted")
    func shellMountDrainsTheInbox() async {
        let file = URL(fileURLWithPath: TestPath.tmpAText)
        let store = makeStore(makeState {
            $0.selectedTab = .settings
            $0.$sharedFileInbox.withLock { $0 = [file] }
        }) {
            $0.connectivity = ConnectivityClient(isOnline: { false }, events: { AsyncStream { $0.finish() } })
            $0.filesClient.fetchPreferences = { _ in UserPreferences() }
        }

        await store.send(.task) {
            $0.selectedTab = .browse
            $0.$sharedFileInbox.withLock { $0 = [] }
        }
        await store.receive(\.browse.receiveSharedFiles)
        await store.receive(\.settings.preferences.loadPreferences)
        await store.receive(\.offline.autoSync)
        await store.receive(\.session.task)
        await store.receive(\.delegate.started)
        await store.receive(\.browse.root.uploads.receiveSharedFiles)
        await store.receive(\.browse.root.uploads.delegate.reviewWanted)
        await store.receive(\.browse.root.uploads.reviewSharedFiles) {
            $0.browse.root.uploads.uploadReview = UploadReviewFeature.State(
                serverURL: serverURL,
                startingDestination: ""
            )
        }
        await store
            .receive(\.browse.root.uploads.uploadReview) { $0.browse.root.uploads.uploadReview?.preparingCount = 1 }
        await store.receive(\.settings.preferences.preferencesResponse) {
            $0.settings.filePreferences.preferencesPhase = .loaded
        }
        await store.receive(\.browse.root.uploads.uploadReview) {
            $0.browse.root.uploads.uploadReview?.preparingCount = 0
            $0.browse.root.uploads.uploadReview?.staging = .failed
            $0.browse.root.uploads.uploadReview?.skippedCount = 1
        }
    }

    @Test("Go enables for a path with something besides spaces", arguments: [
        ("", false), ("   ", false), ("/Documents", true), (" /Documents ", true),
    ])
    func goToFolderValidation(path: String, isEnabled: Bool) {
        var state = GoToFolderFeature.State()
        state.path = path
        #expect(state.isGoEnabled == isEnabled)
    }

    @Test("Asking for Go to Folder again keeps what was typed")
    func goToFolderKeepsTheTypedPath() async {
        let store = makeStore()

        await store.send(.goToFolderPrompted) { $0.macPrompt = .goToFolder(GoToFolderFeature.State()) }
        await store.send(.macPrompt(.presented(.goToFolder(.binding(.set(\.path, "/Docs")))))) {
            var typed = GoToFolderFeature.State()
            typed.path = "/Docs"
            $0.macPrompt = .goToFolder(typed)
        }
        await store.send(.goToFolderPrompted)

        guard case let .goToFolder(folder)? = store.state.macPrompt else {
            Issue.record("Go to Folder is not showing")
            return
        }
        #expect(folder.path == "/Docs")
    }

    @Test("The transfer ring follows running and failed transfers and opens on the running queue")
    func transferRingFollowsTheQueues() {
        func upload(_ status: TransferJobStatus, progress: Double) -> UploadsFeature.UploadJob {
            UploadsFeature.UploadJob(
                id: UUID(0), fileURL: URL(fileURLWithPath: TestPath.tmpAText), fileName: TestFile.aText,
                destination: TestFolder.inbox, progress: progress, status: status
            )
        }
        let idle = makeState()
        #expect(!idle.isTransferRingVisible)

        let running = makeState { $0.uploads.jobs = [upload(.running, progress: 0.5)] }
        #expect(running.isTransferRingVisible)
        #expect(running.transferRingProgress == 0.5)
        #expect(!running.hasTransferFailures)
        #expect(running.transferSheetEntry == .uploads)

        let failed = makeState { $0.uploads.jobs = [upload(.failed("x"), progress: 0)] }
        #expect(failed.isTransferRingVisible)
        #expect(failed.hasTransferFailures)
        #expect(failed.transferSheetEntry == .uploads)

        let offlineFailed = makeState { state in
            state.$offlineProgress.withLock { $0.phase = .failed("x") }
        }
        #expect(offlineFailed.isTransferRingVisible)
        #expect(offlineFailed.transferRingActivity == .failed)
        #expect(offlineFailed.transferSheetEntry == .downloads)
    }
}
