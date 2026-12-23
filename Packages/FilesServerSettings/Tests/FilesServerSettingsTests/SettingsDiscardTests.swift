import ComposableArchitecture
import CoreModels
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsDiscardTests {
    private let serverURL = SettingsTestSupport.serverURL

    private func edited<Value: Equatable>(_ loaded: Value, _ draft: Value) -> SettingsForm<Value> {
        var form = SettingsForm(draft: loaded)
        form.saved(loaded)
        form.draft = draft
        form.errorMessage = TestFailure.adminRequiredForSystemSettings
        return form
    }

    @Test("Discard in Thumbnails brings back what the server has and drops the error")
    func thumbnails() async {
        let loaded = ThumbnailSettings(isEnabled: true, size: 300, quality: 85, concurrency: 8)
        var state = ThumbnailSettingsFeature.State(serverURL: serverURL)
        state.form = edited(loaded, ThumbnailSettings(isEnabled: false, size: 100, quality: 50, concurrency: 2))
        let store = TestStore(initialState: state) { ThumbnailSettingsFeature() }

        await store.send(.discardButtonTapped) {
            $0.form.draft = loaded
            $0.form.errorMessage = nil
        }
        #expect(!store.state.isDirty)
    }

    @Test("Discard in Uploads brings back what the server has and drops the error")
    func uploads() async {
        let loaded = UploadSettings(isChunkedEnabled: true)
        var state = UploadSettingsFeature.State(serverURL: serverURL)
        state.form = edited(loaded, UploadSettings(isChunkedEnabled: false))
        let store = TestStore(initialState: state) { UploadSettingsFeature() }

        await store.send(.discardButtonTapped) {
            $0.form.draft = loaded
            $0.form.errorMessage = nil
        }
        #expect(!store.state.isDirty)
    }

    @Test("Discard in FFmpeg brings back what the server has and drops the error")
    func ffmpeg() async {
        let loaded = FFmpegSettings(ffmpegPath: TestPath.ffmpeg, ffprobePath: "")
        var state = FFmpegSettingsFeature.State(serverURL: serverURL)
        state.form = edited(loaded, FFmpegSettings(ffmpegPath: TestPath.optFFmpeg, ffprobePath: ""))
        let store = TestStore(initialState: state) { FFmpegSettingsFeature() }

        await store.send(.discardButtonTapped) {
            $0.form.draft = loaded
            $0.form.errorMessage = nil
        }
        #expect(!store.state.isDirty)
    }

    @Test("Discard in Access Rules drops added rules and brings back changed ones")
    func accessRules() async {
        let kept = AccessRule(id: "1", path: TestFolder.docs, isRecursive: true, permission: .readOnly)
        var state = AccessRulesFeature.State(serverURL: serverURL)
        state.phase = .loaded
        state.loaded = [kept]
        state.drafts = [
            AccessRule(id: "1", path: TestFolder.docs, isRecursive: true, permission: .hidden),
            AccessRule(id: "2", path: "", isRecursive: true, permission: .readOnly),
        ]
        state.errorMessage = TestFailure.adminRequiredForSystemSettings
        let store = TestStore(initialState: state) { AccessRulesFeature() }

        await store.send(.discardButtonTapped) {
            $0.drafts = [kept]
            $0.errorMessage = nil
        }
        #expect(!store.state.isDirty)
    }

    @Test("Discard in Branding brings back the name and drops the picked logo")
    func branding() async {
        let branding = Branding(appName: "Explorer", appLogoUrl: Branding.defaultLogoPath)
        var state = ServerDetailsFeature.State(serverURL: serverURL, branding: branding)
        state.nameDraft = TestFolder.rivendell
        state.pendingLogoData = Data([1])
        state.errorMessage = TestFailure.adminRequiredForSystemSettings
        let store = TestStore(initialState: state) { ServerDetailsFeature() }

        await store.send(.discardButtonTapped) {
            $0.nameDraft = "Explorer"
            $0.pendingLogoData = nil
            $0.errorMessage = nil
        }
        #expect(!store.state.isDirty)
    }

    @Test("Discard in the Activity Log brings back both settings and drops the error")
    func activityLog() async {
        var state = ActivityLogFeature.State(serverURL: serverURL)
        state.loadedSettings = ActivitySettings(isEnabled: true, retentionDays: 30)
        state.draft.isEnabled = false
        state.draft.retentionText = "7"
        state.settingsError = TestFailure.adminRequiredForSystemSettings
        let store = TestStore(initialState: state) { ActivityLogFeature() }

        await store.send(.discardSettingsButtonTapped) {
            $0.draft.isEnabled = true
            $0.draft.retentionText = "30"
            $0.settingsError = nil
        }
        #expect(!store.state.isSettingsDirty)
    }
}
