import ComposableArchitecture
import FilesServerSettings
import SwiftUI

/// The server administration screens the Administration page pushes, declared on that page so
/// they stack above it.
struct SettingsAdminDestinations: ViewModifier {
    @Bindable var store: StoreOf<SettingsFeature>

    func body(content: Content) -> some View {
        content
            .modifier(SettingsToolDestinations(store: store))
            .navigationDestination(item: $store.scope(
                state: \.admin.activityLog,
                action: \.admin.activityLog
            )) { activityStore in
                ActivityLogView(store: activityStore)
            }
            .navigationDestination(item: $store.scope(
                state: \.admin.serverTools,
                action: \.admin.serverTools
            )) { toolsStore in
                ServerToolsView(store: toolsStore)
            }
            .navigationDestination(item: $store.scope(
                state: \.admin.trashSettings,
                action: \.admin.trashSettings
            )) { trashStore in
                TrashSettingsView(store: trashStore)
            }
            .navigationDestination(item: $store.scope(
                state: \.admin.versionedFiles,
                action: \.admin.versionedFiles
            )) { versionedStore in
                VersionedFilesView(store: versionedStore)
            }
    }
}

#Preview {
    let store = Store(initialState: SettingsFeature.State.preview) { SettingsFeature() }
    NavigationStack {
        SettingsServerAdminSection(store: store)
            .modifier(SettingsAdminDestinations(store: store))
    }
}

private struct SettingsToolDestinations: ViewModifier {
    @Bindable var store: StoreOf<SettingsFeature>

    func body(content: Content) -> some View {
        content
            .navigationDestination(item: $store.scope(
                state: \.admin.thumbnailSettings,
                action: \.admin.thumbnailSettings
            )) { thumbnailStore in
                ThumbnailSettingsView(store: thumbnailStore)
            }
            .navigationDestination(item: $store.scope(
                state: \.admin.accessRules,
                action: \.admin.accessRules
            )) { accessRulesStore in
                AccessRulesView(store: accessRulesStore)
            }
            .navigationDestination(item: $store.scope(
                state: \.admin.uploadSettings,
                action: \.admin.uploadSettings
            )) { uploadStore in
                UploadSettingsView(store: uploadStore)
            }
            .navigationDestination(item: $store.scope(
                state: \.admin.ffmpegSettings,
                action: \.admin.ffmpegSettings
            )) { ffmpegStore in
                FFmpegSettingsView(store: ffmpegStore)
            }
            .navigationDestination(item: $store.scope(
                state: \.admin.searchIndexSettings,
                action: \.admin.searchIndexSettings
            )) { searchIndexStore in
                SearchIndexSettingsView(store: searchIndexStore)
            }
            .navigationDestination(item: $store.scope(
                state: \.admin.folderSizeSettings,
                action: \.admin.folderSizeSettings
            )) { folderSizeStore in
                FolderSizeSettingsView(store: folderSizeStore)
            }
    }
}
