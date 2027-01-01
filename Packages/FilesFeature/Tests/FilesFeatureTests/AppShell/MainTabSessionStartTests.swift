import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesSettings
@testable import FilesTransfers
import Foundation
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabSessionStartTests: MainTabTestSupport {
    @Test("A new session never shows the offline progress a previous account's run left behind")
    func aNewSessionClearsTheOfflineProgressOfThePreviousAccount() async {
        let state = makeState {
            $0.$offlineProgress.withLock {
                $0.phase = .downloading
                $0.currentName = SampleName.reportPDF
                $0.filesTotal = 3
            }
        }
        let store = makeStore(state) {
            $0.connectivity = ConnectivityClient(isOnline: { false }, events: { AsyncStream { $0.finish() } })
            $0.filesClient.fetchPreferences = { _ in UserPreferences() }
        }

        await store.send(.task) {
            $0.$offlineProgress.withLock { $0 = OfflineDownloadProgress() }
        }
        await store.receive(\.settings.preferences.loadPreferences)
        await store.receive(\.offline.autoSync)
        await store.receive(\.session.task)
        await store.receive(\.delegate.started)
        await store.receive(\.transfers.queueActivityChanged)
        await store.receive(\.settings.preferences.preferencesResponse.success) {
            $0.settings.filePreferences.preferencesPhase = .loaded
        }
        #expect(!store.state.isOfflineFailureVisible)
    }
}
