import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FilePreferencesFeatureTests {
    private func makeStore(
        answer: @escaping @Sendable (URL) async throws -> UserPreferences
    ) -> TestStoreOf<FilePreferencesFeature> {
        let state = FilePreferencesFeature.State(
            serverURL: SettingsTestSupport.serverURL,
            accountID: TestID.name(),
            preferencesPhase: .loading
        )
        state.$preferences.withLock { $0 = UserPreferences() }
        return TestStore(initialState: state) {
            FilePreferencesFeature()
        } withDependencies: {
            $0.filesClient.fetchPreferences = answer
        }
    }

    @Test
    func reloadingAdoptsTheServersPreferences() async {
        let store = makeStore { _ in UserPreferences(shouldShowHiddenFiles: true) }

        await store.send(.loadPreferences)
        await store.receive(\.preferencesResponse.success) {
            $0.preferencesPhase = .loaded
            $0.$preferences.withLock { $0 = UserPreferences(shouldShowHiddenFiles: true) }
        }
    }

    @Test
    func aFailedReloadSaysWhy() async {
        let store = makeStore { _ in throw FilesClientError.offline }

        await store.send(.loadPreferences)
        await store.receive(\.preferencesResponse.failure) {
            $0.preferencesPhase = .failed(FilesClientError.offline.userMessage)
        }
    }
}
