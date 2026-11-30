#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import SwiftUI

    private enum Metrics {
        static let contentMinWidth: CGFloat = 600
    }

    struct RegularMainShell: View {
        let store: StoreOf<MainTabFeature>
        @State private var isRailChosen: Bool?
        @FocusedValue(\.topBarSearchText) private var searchText
        @Environment(\.layoutSize) private var layoutSize

        private var canFitSidebar: Bool {
            layoutSize.width - SidebarWidth.ideal >= Metrics.contentMinWidth
        }

        private var isRail: Bool {
            isRailChosen ?? !canFitSidebar
        }

        var body: some View {
            HStack(spacing: .zero) {
                MainTabSidebar(store: store)
                    .environment(\.isSidebarRail, isRail)
                    .frame(width: isRail ? SidebarRail.width : SidebarWidth.ideal)
                VStack(spacing: .zero) {
                    RegularTopBar(
                        store: store,
                        toggleSidebar: { isRailChosen = !isRail },
                        searchText: searchText
                    )
                    PaneCard(title: nil, subtitle: nil) {
                        section
                            .environment(\.isSplitViewDetail, true)
                    }
                    .overlay(alignment: .bottom) {
                        SplitDetailBreadcrumb(store: store)
                    }
                }
            }
            .macChromeBackground()
            .macPalette()
            .ignoresSafeArea(.keyboard, edges: .bottom)
            .animation(DSMotion.controlMorph, value: isRail)
            .onChange(of: canFitSidebar) { isRailChosen = nil }
        }

        @ViewBuilder
        private var section: some View {
            switch store.selectedTab {
            case .browse:
                BrowseTabView(store: store.scope(state: \.browse, action: \.browse))
            case .favorites:
                FavoritesView(store: store.scope(state: \.favorites, action: \.favorites))
            case .shared:
                SharedView(store: store.scope(state: \.shared, action: \.shared))
                    .padding(.horizontal, PaneInset.section)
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
                    .padding(.horizontal, PaneInset.section)
            }
        }
    }

    @MainActor
    private func previewShell(selectedTab: MainTabFeature.Tab, size: CGSize) -> some View {
        var state = MainTabFeature.State(
            serverURL: URL(string: "https://cloud.example.com") ?? URL(fileURLWithPath: "/"),
            user: User.preview
        )
        state.selectedTab = selectedTab
        let store = Store(initialState: state) { MainTabFeature() } withDependencies: {
            $0.filesClient = .previewValue
        }
        return RegularMainShell(store: store)
            .environment(\.layoutSize, size)
            .environment(\.isRegularLayout, true)
            .frame(width: size.width, height: size.height)
    }

    #Preview("Landscape, Trash") {
        previewShell(selectedTab: .trash, size: CGSize(width: 1180, height: 820))
    }

    #Preview("Portrait, rail") {
        previewShell(selectedTab: .downloads, size: CGSize(width: 820, height: 1180))
    }
#endif
