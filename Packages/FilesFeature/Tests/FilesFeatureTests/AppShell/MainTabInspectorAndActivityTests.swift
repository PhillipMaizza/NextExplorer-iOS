import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabInspectorAndActivityTests {
    private func state() -> MainTabFeature.State {
        MainTabFeature.State(serverURL: TestHost.serverURL, user: User.preview)
    }

    @Test("The download bar shows for a running or failed queue, whatever Offline is doing")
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
    }

    @Test(
        "An Offline run shows its activity when it failed, and while running only once the reveal delay passed",
        arguments: [
            (OfflineDownloadProgress.Phase.idle, TransfersFeature.OfflineRunReveal.shown, false),
            (.completed, .shown, false),
            (.waitingForNetwork, .shown, false),
            (.failed("x"), .hidden, true),
            (.preparing, .pending, false),
            (.preparing, .shown, true),
            (.downloading, .pending, false),
            (.downloading, .shown, true),
        ]
    )
    func offlineActivityFollowsThePhaseAndTheReveal(
        phase: OfflineDownloadProgress.Phase,
        reveal: TransfersFeature.OfflineRunReveal,
        isShown: Bool
    ) {
        var state = state()
        state.$offlineProgress.withLock { $0.phase = phase }
        state.transfers.offlineRunReveal = reveal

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
