import ComposableArchitecture
import DesignSystem
import Localization
import SwiftUI

struct SettingsPaneBody: View {
    let store: StoreOf<SettingsFeature>
    let category: SettingsCategory
    let onLicenses: () -> Void

    static func subtitle(in store: StoreOf<SettingsFeature>, for category: SettingsCategory) -> String? {
        guard category == .trash else { return category.subtitle }
        return store.trashSettings?.latestMaintenanceZone
            .map { L10n.TrashSettings.lastPass(TrashSettingsView.lastPass(for: $0)) }
    }

    var body: some View {
        switch category {
        case .accounts:
            MacAccountsSettingsTab(store: store)
        case .appearance:
            MacAppearanceSettingsTab()
        case .files:
            MacFilesSettingsTab(store: store)
        case .folders:
            MacFoldersSettingsTab(store: store)
        case .storage:
            MacStorageSettingsTab(store: store)
        case .apiTokens:
            if let tokensStore = store.scope(state: \.apiTokens, action: \.apiTokens.presented) {
                MacAPITokensPane(store: tokensStore)
            } else {
                Color.clear.onAppear { store.send(.apiTokensButtonTapped) }
            }
        case .server:
            if let detailStore = store.scope(state: \.serverDetails, action: \.serverDetails.presented) {
                MacServerSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.serverDetailsButtonTapped) }
            }
        case .users:
            if let detailStore = store.scope(state: \.userManagement, action: \.userManagement.presented) {
                MacUsersSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.userManagementButtonTapped) }
            }
        case .thumbnails:
            if let detailStore = store.scope(state: \.thumbnailSettings, action: \.thumbnailSettings.presented) {
                MacThumbnailSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.thumbnailSettingsButtonTapped) }
            }
        case .about:
            MacSettingsInfoPane(
                onTip: { store.send(.tipJarButtonTapped) },
                onLicenses: { onLicenses() }
            )
        case .accessRules:
            if let detailStore = store.scope(state: \.accessRules, action: \.accessRules.presented) {
                MacAccessRulesPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.accessRulesButtonTapped) }
            }
        case .uploads:
            if let detailStore = store.scope(state: \.uploadSettings, action: \.uploadSettings.presented) {
                MacUploadSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.uploadSettingsButtonTapped) }
            }
        case .searchIndex:
            if let detailStore = store
                .scope(state: \.searchIndexSettings, action: \.searchIndexSettings.presented)
            {
                MacSearchIndexSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.searchIndexSettingsButtonTapped) }
            }
        case .folderSize:
            if let detailStore = store.scope(state: \.folderSizeSettings, action: \.folderSizeSettings.presented) {
                MacFolderSizeSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.folderSizeSettingsButtonTapped) }
            }
        case .ffmpeg:
            if let detailStore = store.scope(state: \.ffmpegSettings, action: \.ffmpegSettings.presented) {
                MacFFmpegSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.ffmpegSettingsButtonTapped) }
            }
        case .activity:
            if let detailStore = store.scope(state: \.activityLog, action: \.activityLog.presented) {
                MacActivityLogPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.activityLogButtonTapped) }
            }
        case .serverTools:
            if let detailStore = store.scope(state: \.serverTools, action: \.serverTools.presented) {
                MacServerToolsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.serverToolsButtonTapped) }
            }
        case .trash:
            if let detailStore = store.scope(state: \.trashSettings, action: \.trashSettings.presented) {
                MacTrashSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.trashSettingsButtonTapped) }
            }
        case .versions:
            if let detailStore = store.scope(state: \.versionedFiles, action: \.versionedFiles.presented) {
                MacVersionedFilesPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.versionedFilesButtonTapped) }
            }
        }
    }
}

#Preview("Accounts") {
    SettingsPaneBody(
        store: Store(initialState: SettingsFeature.State.preview) { SettingsFeature() },
        category: .accounts,
        onLicenses: {}
    )
}

#Preview("Appearance, dark") {
    SettingsPaneBody(
        store: Store(initialState: SettingsFeature.State.preview) { SettingsFeature() },
        category: .appearance,
        onLicenses: {}
    )
    .preferredColorScheme(.dark)
}

#Preview("Info") {
    SettingsPaneBody(
        store: Store(initialState: SettingsFeature.State.preview) { SettingsFeature() },
        category: .about,
        onLicenses: {}
    )
}
