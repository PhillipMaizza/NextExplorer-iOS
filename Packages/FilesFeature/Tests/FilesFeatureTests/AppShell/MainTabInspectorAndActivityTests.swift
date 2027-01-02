import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSettings
import FilesSupportTestSupport
@testable import FilesTransfers
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabInspectorAndActivityTests {
    private func state() -> MainTabFeature.State {
        MainTabFeature.State(serverURL: TestHost.serverURL, user: User.preview)
    }

    @Test("The download bar shows while a download waits or failed, and not once it is done")
    func aVisibleQueueAlwaysShowsTheActivity() {
        var state = state()
        #expect(!state.showsDownloadActivity)

        state.downloadQueue.jobs = [DownloadQueueFeature.DownloadJob(
            id: UUID(0),
            item: BrowseFixtures.file(TestFile.aText),
            status: .queued
        )]
        #expect(state.showsDownloadActivity)

        state.downloadQueue.jobs = [DownloadQueueFeature.DownloadJob(
            id: UUID(0),
            item: BrowseFixtures.file(TestFile.aText),
            status: .completed
        )]
        #expect(!state.showsDownloadActivity)

        state.downloadQueue.jobs[id: UUID(0)]?.status = .failed(TestFailure.offline)
        #expect(state.showsDownloadActivity)
    }

    @Test(
        "An Offline run shows its activity while it prepares, downloads or has failed",
        arguments: [
            (OfflineDownloadProgress.Phase.idle, false),
            (.completed, false),
            (.waitingForNetwork, false),
            (.failed("x"), true),
            (.preparing, true),
            (.downloading, true),
        ]
    )
    func offlineActivityFollowsThePhase(phase: OfflineDownloadProgress.Phase, isShown: Bool) {
        let state = state()
        state.$offlineProgress.withLock { $0.phase = phase }

        #expect(state.showsDownloadActivity == isShown)
    }

    @Test("Closing the inspector does nothing on Settings and Trash", arguments: [
        MainTabFeature.Tab.settings,
        .trash,
    ])
    func noInspectorToCloseOnSettingsOrTrash(tab: MainTabFeature.Tab) async {
        var state = state()
        state.selectedTab = tab
        let store = TestStore(initialState: state) { MainTabFeature() }

        await store.send(.closeInspectorRequested)
    }

    @Test("Closing the inspector on Browse closes the one of the visible folder")
    func closingOnBrowseTargetsTheVisibleFolder() async {
        let store = TestStore(initialState: state()) { MainTabFeature() }

        await store.send(.closeInspectorRequested)
        await store.receive(\.browse.commandInVisibleFolder)
        await store.receive(\.browse.root.inspector.infoDismissed)
    }
}
