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
        return store.admin.trashSettings?.latestMaintenanceZone
            .map { L10n.TrashSettings.lastPass($0.lastPassLine) }
    }

    var body: some View {
        switch category {
        case .accounts:
            RegularAccountsSettingsTab(store: store)
        case .appearance:
            RegularAppearanceSettingsTab()
        case .files:
            RegularFilesSettingsTab(store: store)
        case .folders:
            RegularFoldersSettingsTab(store: store)
        case .storage:
            RegularStorageSettingsTab(store: store)
        case .apiTokens:
            if let tokensStore = store.scope(state: \.security.apiTokens, action: \.security.apiTokens.presented) {
                RegularAPITokensPane(store: tokensStore)
            } else {
                Color.clear.onAppear { store.send(.security(.apiTokensButtonTapped)) }
            }
        case .server:
            if let detailStore = store.scope(state: \.admin.serverDetails, action: \.admin.serverDetails.presented) {
                RegularServerSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.server))) }
            }
        case .users:
            if let detailStore = store.scope(state: \.admin.userManagement, action: \.admin.userManagement.presented) {
                RegularUsersSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.users))) }
            }
        case .thumbnails:
            if let detailStore = store.scope(
                state: \.admin.thumbnailSettings,
                action: \.admin.thumbnailSettings.presented
            ) {
                RegularThumbnailSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.thumbnails))) }
            }
        case .about:
            RegularSettingsInfoPane(
                onTip: { store.send(.tipJarButtonTapped) },
                onLicenses: { onLicenses() }
            )
        case .accessRules:
            if let detailStore = store.scope(state: \.admin.accessRules, action: \.admin.accessRules.presented) {
                RegularAccessRulesPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.accessRules))) }
            }
        case .uploads:
            if let detailStore = store.scope(state: \.admin.uploadSettings, action: \.admin.uploadSettings.presented) {
                RegularUploadSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.uploads))) }
            }
        case .searchIndex:
            if let detailStore = store
                .scope(state: \.admin.searchIndexSettings, action: \.admin.searchIndexSettings.presented)
            {
                RegularSearchIndexSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.searchIndex))) }
            }
        case .folderSize:
            if let detailStore = store
                .scope(state: \.admin.folderSizeSettings, action: \.admin.folderSizeSettings.presented)
            {
                RegularFolderSizeSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.folderSize))) }
            }
        case .ffmpeg:
            if let detailStore = store.scope(state: \.admin.ffmpegSettings, action: \.admin.ffmpegSettings.presented) {
                RegularFFmpegSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.ffmpeg))) }
            }
        case .activity:
            if let detailStore = store.scope(state: \.admin.activityLog, action: \.admin.activityLog.presented) {
                RegularActivityLogPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.activity))) }
            }
        case .serverTools:
            if let detailStore = store.scope(state: \.admin.serverTools, action: \.admin.serverTools.presented) {
                RegularServerToolsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.serverTools))) }
            }
        case .trash:
            if let detailStore = store.scope(state: \.admin.trashSettings, action: \.admin.trashSettings.presented) {
                RegularTrashSettingsPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.trash))) }
            }
        case .versions:
            if let detailStore = store.scope(state: \.admin.versionedFiles, action: \.admin.versionedFiles.presented) {
                RegularVersionedFilesPane(store: detailStore)
            } else {
                Color.clear.onAppear { store.send(.admin(.paneOpened(.versions))) }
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
