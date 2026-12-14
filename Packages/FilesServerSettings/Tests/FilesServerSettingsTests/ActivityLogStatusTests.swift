import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ActivityLogStatusTests {
    typealias Status = ActivityLogFeature.State.SettingsStatus

    private enum Constants {
        static let retentionDays = 30
    }

    private let activity = ActivitySettings(isEnabled: true, retentionDays: Constants.retentionDays)

    private func state(_ status: Status) -> ActivityLogFeature.State {
        var state = ActivityLogFeature.State(serverURL: TestHost.serverURL)
        state.settingsStatus = status
        return state
    }

    struct ReadingCase: Sendable {
        let status: Status
        let isUnavailable: Bool
        let isSaving: Bool
        let isSaveEnabled: Bool
    }

    @Test("Each status reads as one screen state, and only a ready form saves its edits", arguments: [
        ReadingCase(status: .ready, isUnavailable: false, isSaving: false, isSaveEnabled: true),
        ReadingCase(status: .unavailable, isUnavailable: true, isSaving: false, isSaveEnabled: false),
        ReadingCase(status: .saving, isUnavailable: false, isSaving: true, isSaveEnabled: false),
    ])
    func readings(_ testCase: ReadingCase) {
        var state = state(testCase.status)
        state.loadedSettings = activity
        state.draft.isEnabled = false

        #expect(state.isUnavailable == testCase.isUnavailable)
        #expect(state.isSavingSettings == testCase.isSaving)
        #expect(state.isSaveSettingsEnabled == testCase.isSaveEnabled)
    }

    @Test("A settings answer sets the status from every state, except while a save is running", arguments: [
        (Status.ready, false, Status.unavailable),
        (.unavailable, false, .unavailable),
        (.saving, false, .saving),
        (.ready, true, .ready),
        (.unavailable, true, .ready),
        (.saving, true, .saving),
    ])
    func settingsAnswer(from: Status, hasActivity: Bool, expected: Status) async {
        let activity = activity
        let store = TestStore(initialState: state(from)) { ActivityLogFeature() }
        let settings = hasActivity ? SystemSettings(activity: activity) : SystemSettings()

        guard from != .saving, from != expected || hasActivity else {
            await store.send(.settingsResponse(.success(settings)))
            return
        }
        await store.send(.settingsResponse(.success(settings))) {
            $0.settingsStatus = expected
            if hasActivity {
                $0.loadedSettings = activity
                $0.draft.isEnabled = true
                $0.draft.retentionText = String(Constants.retentionDays)
            }
        }
    }

    @Test("Save sends edits only from a ready form, never while unavailable or already saving", arguments: [
        Status.ready,
        .unavailable,
        .saving,
    ])
    func saveButtonTapped(from: Status) async {
        var state = state(from)
        state.loadedSettings = activity
        state.draft.retentionText = String(Constants.retentionDays)
        let patches = LockIsolated<[SystemSettingsPatch]>([])
        let store = TestStore(initialState: state) { ActivityLogFeature() } withDependencies: {
            $0.filesClient.updateSystemSettings = { _, patch in
                patches.withValue { $0.append(patch) }
                throw FilesClientError.offline
            }
        }

        guard from == .ready else {
            await store.send(.saveSettingsButtonTapped)
            #expect(patches.value.isEmpty)
            return
        }
        await store.send(.saveSettingsButtonTapped) { $0.settingsStatus = .saving }
        await store.receive(\.saveSettingsResponse.failure) {
            $0.settingsStatus = .ready
            $0.settingsError = L10n.Error.offline
        }
        #expect(patches.value == [SystemSettingsPatch(activity: ActivitySettings(
            isEnabled: false,
            retentionDays: Constants.retentionDays
        ))])
    }
}
