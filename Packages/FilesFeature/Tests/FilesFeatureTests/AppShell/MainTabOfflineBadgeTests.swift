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

    private func finish(_ store: TestStoreOf<MainTabFeature>, newFiles: Int) async {
        await store.send(.offline(.completed)) {
            $0.$offlineProgress.withLock { $0.phase = .completed }
        }
        if newFiles > 0 {
            await store.receive(\.offline.delegate.runChanged) { $0.unseenOfflineFiles = newFiles }
        } else {
            await store.receive(\.offline.delegate.runChanged)
        }
        await store.receive(\.transfers.queueActivityChanged)
        await store.receive(\.offlineManage.onAppear) { $0.offlineManage.phase = .loaded }
        await store.receive(\.offlineManage.usagesLoaded)
    }

    @Test(
        "Only a run that kept files while another section was open puts their number on Offline",
        arguments: [
            (MainTabFeature.Tab.browse, 2, 2),
            (.downloads, 2, 0),
            (.browse, 0, 0),
        ]
    )
    func aFinishedRunCountsTheNewFilesOnlyWhenTheyLandedElsewhere(
        tab: MainTabFeature.Tab,
        filesDone: Int,
        newFiles: Int
    ) async {
        let store = makeStore(downloadingState(on: tab, filesDone: filesDone))

        await finish(store, newFiles: newFiles)
    }

    @Test("Opening Offline clears the number")
    func openingOfflineClearsTheNumber() async {
        var state = downloadingState(on: .browse, filesDone: 2)
        state.unseenOfflineFiles = 2
        let store = makeStore(state)

        await store.send(.tabSelected(.downloads)) {
            $0.selectedTab = .downloads
            $0.unseenOfflineFiles = 0
        }
        await store.receive(\.offlineManage.onAppear) { $0.offlineManage.phase = .loaded }
        await store.receive(\.offlineManage.usagesLoaded)
    }

    @Test("Another section keeps the number")
    func anotherSectionKeepsTheNumber() async {
        var state = downloadingState(on: .browse, filesDone: 2)
        state.unseenOfflineFiles = 2
        let store = makeStore(state)

        await store.send(.tabSelected(.favorites)) {
            $0.selectedTab = .favorites
        }
    }
}
