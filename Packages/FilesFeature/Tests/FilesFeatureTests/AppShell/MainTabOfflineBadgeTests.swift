import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
@testable import FilesTransfers
import Foundation
import Testing
import TestUtils

/// The dot on Offline: a finished run that stored files while another section was on screen shows
/// it, and opening Offline, however it is reached, clears it.
@Suite(.isolatedDependencies)
@MainActor
struct MainTabOfflineBadgeTests: MainTabTestSupport {
    private func downloadingState(on tab: MainTabFeature.Tab, filesDone: Int) -> MainTabFeature.State {
        makeState {
            $0.selectedTab = tab
            $0.$offlineProgress.withLock {
                $0.phase = .downloading
                $0.filesTotal = 2
                $0.filesDone = filesDone
            }
        }
    }

    private func finish(_ store: TestStoreOf<MainTabFeature>, showsDot: Bool) async {
        await store.send(.offline(.completed)) {
            $0.$offlineProgress.withLock { $0.phase = .completed }
        }
        if showsDot {
            await store.receive(\.offline.delegate.runChanged) { $0.hasUnseenOfflineFiles = true }
        } else {
            await store.receive(\.offline.delegate.runChanged)
        }
        await store.receive(\.transfers.queueActivityChanged)
        await store.receive(\.offlineManage.onAppear)
        await store.receive(\.offlineManage.usagesLoaded) { $0.offlineManage.phase = .loaded }
    }

    @Test(
        "Only a run that kept files while another section was open puts a dot on Offline",
        arguments: [
            (MainTabFeature.Tab.browse, 2, true),
            (.downloads, 2, false),
            (.browse, 0, false),
        ]
    )
    func aFinishedRunShowsTheDotOnlyWhenNewFilesLandedElsewhere(
        tab: MainTabFeature.Tab,
        filesDone: Int,
        showsDot: Bool
    ) async {
        let store = makeStore(downloadingState(on: tab, filesDone: filesDone))

        await finish(store, showsDot: showsDot)
    }

    @Test("Opening Offline clears the dot")
    func openingOfflineClearsTheDot() async {
        var state = downloadingState(on: .browse, filesDone: 2)
        state.hasUnseenOfflineFiles = true
        let store = makeStore(state)

        await store.send(.tabSelected(.downloads)) {
            $0.selectedTab = .downloads
            $0.hasUnseenOfflineFiles = false
        }
        await store.receive(\.offlineManage.onAppear)
        await store.receive(\.offlineManage.usagesLoaded) { $0.offlineManage.phase = .loaded }
    }

    @Test("Another section keeps the dot")
    func anotherSectionKeepsTheDot() async {
        var state = downloadingState(on: .browse, filesDone: 2)
        state.hasUnseenOfflineFiles = true
        let store = makeStore(state)

        await store.send(.tabSelected(.favorites)) {
            $0.selectedTab = .favorites
        }
    }
}
