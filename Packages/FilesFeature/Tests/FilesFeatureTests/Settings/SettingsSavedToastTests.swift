import ComposableArchitecture
@testable import FilesFeature
import Foundation
import Localization
import Testing

@MainActor
struct SettingsSavedToastTests: SettingsFeatureTestSupport {
    @Test(
        "Saving any server settings pane confirms it once, then the toast is cleared",
        arguments: [
            SavedPane(
                open: { $0.thumbnailSettings = ThumbnailSettingsFeature.State(serverURL: $1) },
                saved: .thumbnailSettings(.presented(.delegate(.saved)))
            ),
            SavedPane(
                open: { $0.accessRules = AccessRulesFeature.State(serverURL: $1) },
                saved: .accessRules(.presented(.delegate(.saved)))
            ),
            SavedPane(
                open: { $0.uploadSettings = UploadSettingsFeature.State(serverURL: $1) },
                saved: .uploadSettings(.presented(.delegate(.saved)))
            ),
            SavedPane(
                open: { $0.ffmpegSettings = FFmpegSettingsFeature.State(serverURL: $1) },
                saved: .ffmpegSettings(.presented(.delegate(.saved)))
            ),
            SavedPane(
                open: { $0.searchIndexSettings = SearchIndexSettingsFeature.State(serverURL: $1) },
                saved: .searchIndexSettings(.presented(.delegate(.saved)))
            ),
            SavedPane(
                open: { $0.folderSizeSettings = FolderSizeSettingsFeature.State(serverURL: $1) },
                saved: .folderSizeSettings(.presented(.delegate(.saved)))
            ),
        ]
    )
    func savingAPaneConfirmsIt(_ pane: SavedPane) async {
        var state = makeState()
        pane.open(&state, serverURL)
        let store = makeStore(state: state)

        await store.send(pane.saved) {
            $0.savedToast = L10n.Settings.changesSaved
        }
        await store.send(.savedToastShown) { $0.savedToast = nil }
    }

    struct SavedPane: Sendable, CustomTestStringConvertible {
        let open: @Sendable (inout SettingsFeature.State, URL) -> Void
        let saved: SettingsFeature.Action

        var testDescription: String {
            "\(saved)"
        }
    }
}
