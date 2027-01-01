import ComposableArchitecture
import CoreModels
import DesignSystem
@testable import FilesServerSettings
@testable import FilesSettings
import FilesSettingsTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsSavedToastTests: SettingsFeatureTestSupport {
    @Test(
        "Saving any server settings pane confirms it once, then the toast is cleared",
        arguments: [
            SavedPane(
                open: { $0.admin.thumbnailSettings = ThumbnailSettingsFeature.State(serverURL: $1) },
                saved: .admin(.thumbnailSettings(.presented(.delegate(.saved))))
            ),
            SavedPane(
                open: { $0.admin.accessRules = AccessRulesFeature.State(serverURL: $1) },
                saved: .admin(.accessRules(.presented(.delegate(.saved))))
            ),
            SavedPane(
                open: { $0.admin.uploadSettings = UploadSettingsFeature.State(serverURL: $1) },
                saved: .admin(.uploadSettings(.presented(.delegate(.saved))))
            ),
            SavedPane(
                open: { $0.admin.ffmpegSettings = FFmpegSettingsFeature.State(serverURL: $1) },
                saved: .admin(.ffmpegSettings(.presented(.delegate(.saved))))
            ),
            SavedPane(
                open: { $0.admin.searchIndexSettings = SearchIndexSettingsFeature.State(serverURL: $1) },
                saved: .admin(.searchIndexSettings(.presented(.delegate(.saved))))
            ),
            SavedPane(
                open: { $0.admin.folderSizeSettings = FolderSizeSettingsFeature.State(serverURL: $1) },
                saved: .admin(.folderSizeSettings(.presented(.delegate(.saved))))
            ),
        ]
    )
    func savingAPaneConfirmsIt(_ pane: SavedPane) async {
        var state = makeState()
        pane.open(&state, serverURL)
        let store = makeStore(state: state)

        await store.send(pane.saved) {
            $0.admin.savedToast = DSToastNotice(L10n.Settings.changesSaved, serial: 1)
        }
        await store.send(.admin(.savedToastDismissed)) { $0.admin.savedToast = nil }
    }

    @Test("Saving the trash settings confirms it once")
    func savingTrashSettingsConfirmsIt() async {
        var state = makeState()
        state.admin.trashSettings = TrashSettingsFeature.State(serverURL: serverURL)
        let store = TestStore(initialState: state) {
            SettingsFeature()
        } withDependencies: {
            $0.filesClient.fetchTrashZones = { _ in [] }
            $0.filesClient.listUsers = { _ in [] }
        }

        await store.send(.admin(.trashSettings(.presented(.saveResponse(.success(
            TrashSettingsFeature.SavedSettings(trash: nil, versions: nil)
        )))))) {
            $0.admin.trashSettings?.phase = .loaded
            $0.admin.trashSettings?.zonesPhase = .loading
        }
        await store.receive(\.admin.trashSettings.delegate) {
            $0.admin.savedToast = DSToastNotice(L10n.Settings.changesSaved, serial: 1)
        }
        await store.receive(\.admin.trashSettings.presented.zonesResponse.success) {
            $0.admin.trashSettings?.zonesPhase = .loaded
        }
    }

    @Test("Saving the activity log settings confirms it once")
    func savingActivityLogSettingsConfirmsIt() async {
        var state = makeState()
        state.admin.activityLog = ActivityLogFeature.State(serverURL: serverURL)
        let store = TestStore(initialState: state) {
            SettingsFeature()
        } withDependencies: {
            $0.filesClient.fetchActivity = { _, _, _ in ActivityPage(events: [], nextBefore: nil) }
        }

        await store.send(.admin(.activityLog(.presented(.saveSettingsResponse(.success(
            ActivitySettings(isEnabled: true, retentionDays: 30)
        )))))) {
            $0.admin.activityLog?.loadedSettings = ActivitySettings(isEnabled: true, retentionDays: 30)
            $0.admin.activityLog?.draft.isEnabled = true
            $0.admin.activityLog?.draft.retentionText = "30"
            $0.admin.activityLog?.isLogEnabled = true
            $0.admin.activityLog?.phase = .loading
        }
        await store.receive(\.admin.activityLog.delegate) {
            $0.admin.savedToast = DSToastNotice(L10n.Settings.changesSaved, serial: 1)
        }
        await store.receive(\.admin.activityLog.presented.pageResponse) {
            $0.admin.activityLog?.phase = .loaded
            $0.admin.activityLog?.isLogEnabled = false
        }
    }

    struct SavedPane: Sendable, CustomTestStringConvertible {
        let open: @Sendable (inout SettingsFeature.State, URL) -> Void
        let saved: SettingsFeature.Action

        var testDescription: String {
            "\(saved)"
        }
    }
}
