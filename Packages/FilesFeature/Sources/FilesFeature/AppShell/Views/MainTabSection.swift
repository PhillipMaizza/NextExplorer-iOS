import ComposableArchitecture
import CoreModels
import FilesSettings
import FilesShared
import FilesTrash
import SampleData
import SwiftUI

struct MainTabSection: View {
    let store: StoreOf<MainTabFeature>
    let tab: MainTabFeature.Tab

    var body: some View {
        screen.tint(Color.accent)
    }

    @ViewBuilder
    private var screen: some View {
        switch tab {
        case .browse:
            BrowseTabView(store: store.scope(state: \.browse, action: \.browse))
        case .favorites:
            FavoritesView(store: store.scope(state: \.favorites, action: \.favorites))
        case .shared:
            SharedTabView(
                store: store.scope(state: \.shared, action: \.shared),
                folders: store.scope(state: \.sharedBrowse, action: \.sharedBrowse)
            )
        case .downloads:
            OfflineTabView(
                store: store.scope(state: \.downloads, action: \.downloads),
                offlineStore: store.scope(state: \.offlineManage, action: \.offlineManage),
                favorites: store.favorites.favorites
            )
        case .settings:
            SettingsView(store: store.scope(state: \.settings, action: \.settings))
        case .trash:
            TrashTableView(store: store.scope(state: \.trash, action: \.trash))
        }
    }
}

#Preview {
    MainTabSection(
        store: Store(initialState: MainTabFeature.State(serverURL: SampleServer.cloudURL, user: User.preview)) {
            MainTabFeature()
        } withDependencies: {
            $0.filesClient = .previewValue
        },
        tab: .browse
    )
}
