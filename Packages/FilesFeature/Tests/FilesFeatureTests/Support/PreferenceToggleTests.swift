import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesSupport
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct PreferenceToggleTests {
    @Test("Browse shows a toggled preference at once and saves it to the server")
    func browseSharesAndSavesAPreference() async {
        let saved = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(BrowseFixtures.loadedState()) {
            $0.filesClient
                .updatePreference = { _, key, value in saved.withValue { $0.append("\(key.rawValue)=\(value)") } }
        }

        await store.send(.preferenceToggled(.showThumbnails, false)) { state in
            state.$preferences.withLock { $0[.showThumbnails] = false }
        }
        await store.finish()

        #expect(saved.value == ["showThumbnails=false"])
    }

    @Test("Offline shows a toggled preference at once and saves it to the server")
    func offlineSharesAndSavesAPreference() async {
        let saved = LockIsolated<[String]>([])
        let store = TestStore(initialState: OfflineTabFeature.State(serverURL: TestHost.serverURL)) {
            OfflineTabFeature()
        } withDependencies: {
            $0.filesClient
                .updatePreference = { _, key, value in saved.withValue { $0.append("\(key.rawValue)=\(value)") } }
        }

        await store.send(.preferenceToggled(.showHiddenFiles, true)) { state in
            state.$preferences.withLock { $0[.showHiddenFiles] = true }
        }
        await store.finish()

        #expect(saved.value == ["showHiddenFiles=true"])
    }
}
