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
    struct ToggleCase: Sendable {
        let action: SettingsFeature.Action
        let key: UserPreferenceKey
        let value: Bool
        let expected: UserPreferences
    }

    @Test(arguments: [
        ToggleCase(
            action: .preferences(.showHiddenFilesToggled(true)),
            key: .showHiddenFiles,
            value: true,
            expected: UserPreferences(shouldShowHiddenFiles: true, shouldShowThumbnails: true)
        ),
        ToggleCase(
            action: .preferences(.setShowThumbnails(false)),
            key: .showThumbnails,
            value: false,
            expected: UserPreferences(shouldShowHiddenFiles: false, shouldShowThumbnails: false)
        ),
    ])
    func aToggleUpdatesTheSharedPreferencesAndPersistsOptimistically(_ testCase: ToggleCase) async {
        let recorded = LockIsolated<[String]>([])
        let store = TestStore(initialState: makeState()) {
            SettingsFeature()
        } withDependencies: {
            $0.filesClient.updatePreference = { _, key, value in
                recorded.withValue { $0.append("\(key.rawValue)=\(value)") }
            }
        }

        await store.send(testCase.action) { state in
            state.$preferences.withLock { $0 = testCase.expected }
        }
        await store.finish()

        #expect(recorded.value == ["\(testCase.key.rawValue)=\(testCase.value)"])
    }

    @Test
    func aFailedPersistLeavesTheOptimisticToggleInPlace() async {
        // Fire and forget by design: a failed PATCH does not roll the switch back.
        let store = TestStore(initialState: makeState()) {
            SettingsFeature()
        } withDependencies: {
            $0.filesClient.updatePreference = { _, _, _ in throw FilesClientError.network(TestFailure.offline) }
        }

        await store.send(.preferences(.showHiddenFilesToggled(true))) { state in
            state.$preferences
                .withLock { $0 = UserPreferences(shouldShowHiddenFiles: true, shouldShowThumbnails: true) }
        }
        await store.finish()

        #expect(store.state.preferences.shouldShowHiddenFiles)
    }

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
