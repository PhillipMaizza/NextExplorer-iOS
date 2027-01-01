import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesSettings
import FilesSupport
@testable import FilesTransfers
import Foundation
import Localization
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

    @Test("A window opened again while uploads run does not call them failed")
    func runningUploadsAreNotCalledFailed() async {
        @Shared(.unfinishedUploads) var unfinished
        $unfinished.withLock { $0 = 1 }
        let state = makeState {
            $0.uploads.jobs = [UploadsFeature.UploadJob(
                upload: PendingUpload(
                    id: UUID(0), fileURL: URL(filePath: SampleName.reportPDF), fileName: SampleName.reportPDF,
                    destination: TestFolder.docs
                ),
                progress: 0,
                status: .running
            )]
        }
        let store = makeStore(state) {
            $0.connectivity = ConnectivityClient(isOnline: { false }, events: { AsyncStream { $0.finish() } })
            $0.filesClient.fetchPreferences = { _ in UserPreferences() }
        }

        await store.send(.task)
        await store.receive(\.settings.preferences.loadPreferences)
        await store.receive(\.offline.autoSync)
        await store.receive(\.session.task)
        await store.receive(\.delegate.started)
        await store.receive(\.settings.preferences.preferencesResponse.success) {
            $0.settings.filePreferences.preferencesPhase = .loaded
        }
        #expect(unfinished == 1)
    }

    @Test("Uploads an earlier run never finished are said once at the next start")
    func uploadsLostByAnEarlierRunAreSaid() async {
        @Shared(.unfinishedUploads) var unfinished
        $unfinished.withLock { $0 = 2 }
        let store = makeStore(makeState { _ in }) {
            $0.connectivity = ConnectivityClient(isOnline: { false }, events: { AsyncStream { $0.finish() } })
            $0.filesClient.fetchPreferences = { _ in UserPreferences() }
        }

        await store.send(.task) { $0.saveFailedNotice = L10n.Uploads.barFailedMany(2) }
        await store.receive(\.settings.preferences.loadPreferences)
        await store.receive(\.offline.autoSync)
        await store.receive(\.session.task)
        await store.receive(\.delegate.started)
        await store.receive(\.settings.preferences.preferencesResponse.success) {
            $0.settings.filePreferences.preferencesPhase = .loaded
        }
        #expect(unfinished == 0)
    }
}
