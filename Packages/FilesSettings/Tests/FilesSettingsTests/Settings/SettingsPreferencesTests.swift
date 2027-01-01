import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import FilesSettingsTestSupport
import Foundation
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsPreferencesTests: SettingsFeatureTestSupport {
    @Test
    func aSecondToggleOfTheSameSwitchReplacesTheSaveStillInFlight() async throws {
        let firstStarted = AsyncGate()
        let hold = AsyncGate()
        let calls = LockIsolated<[Bool]>([])
        let store = TestStore(initialState: makeState()) {
            SettingsFeature()
        } withDependencies: {
            $0.filesClient.updatePreference = { _, _, value in
                let isFirst = calls.withValue { calls -> Bool in
                    calls.append(value)
                    return calls.count == 1
                }
                if isFirst {
                    firstStarted.open()
                    try await hold.wait()
                }
            }
        }

        await store.send(.preferences(.showHiddenFilesToggled(true))) { state in
            state.$preferences
                .withLock { $0 = UserPreferences(shouldShowHiddenFiles: true, shouldShowThumbnails: true) }
        }
        try await firstStarted.wait()
        await store.send(.preferences(.showHiddenFilesToggled(false))) { state in
            state.$preferences
                .withLock { $0 = UserPreferences(shouldShowHiddenFiles: false, shouldShowThumbnails: true) }
        }
        await store.finish()

        #expect(calls.value == [true, false])
    }
}
