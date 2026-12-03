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
        @State private var browseOpener: SectionOpener
        @State private var offlineOpener: SectionOpener
        @Environment(\.layoutSize) private var layoutSize

        init(store: StoreOf<MainTabFeature>) {
            self.store = store
            _browseOpener = State(initialValue: SectionOpener { store.send(.tabSelected(.browse)) })
            _offlineOpener = State(initialValue: SectionOpener { store.send(.tabSelected(.downloads)) })
        }

        private var canFitSidebar: Bool {
            layoutSize.width - SidebarWidth.ideal >= Metrics.contentMinWidth
        }

        private var canFitInspectorBesideSidebar: Bool {
            layoutSize.width - SidebarWidth.ideal - InspectorMetrics.reserve >= Metrics.contentMinWidth
        }

        private var isInspectorOpen: Bool {
            store.isInspectorOpen
        }

        private var isInspectorCrowding: Bool {
            isInspectorOpen && !canFitInspectorBesideSidebar
        }

        private var isRail: Bool {
            isInspectorCrowding || (isRailChosen ?? !canFitSidebar)
        }

        private var sidebarToggle: SidebarToggle {
            SidebarToggle(toggle: toggleSidebar)
        }

        private func toggleSidebar() {
            guard isInspectorCrowding else {
                isRailChosen = !isRail
                return
            }
            store.send(.closeInspectorRequested)
            isRailChosen = false
        }

        var body: some View {
            HStack(spacing: .zero) {
                MainTabSidebar(store: store)
                    .environment(\.isSidebarRail, isRail)
                    .environment(\.sidebarToggle, sidebarToggle)
                    .frame(width: isRail ? SidebarRail.width : SidebarWidth.ideal)
                    .overlay(alignment: .topTrailing) {
                        if !isRail {
                            SidebarToggleButton(toggle: sidebarToggle)
                                .frame(height: PaneBarMetrics.midline * 2)
                                .padding(.top, PaneBarMetrics.top)
                                .padding(.trailing, .space8)
                        }
                    }
                PaneCard(title: nil, subtitle: nil, reserve: isInspectorOpen ? InspectorMetrics.reserve : .zero) {
                    section
                        .environment(\.isSplitViewDetail, true)
                        .environment(\.showBrowse, browseOpener)
                        .environment(\.showOffline, offlineOpener)
                        .environment(\.serverHost, store.browse.root.serverURL.host())
                        .monitorsDeviceNetwork()
                }
                .padding(.top, PaneBarMetrics.top)
            }
            .macChromeBackground()
            .macPalette()
            .ignoresSafeArea(.keyboard, edges: .bottom)
            .modifier(TipJarPresentation(store: store.scope(state: \.settings, action: \.settings)))
            .animation(DSMotion.paneResize, value: isRail)
            .animation(DSMotion.paneResize, value: isInspectorOpen)
            .onChange(of: canFitSidebar) { isRailChosen = nil }
            .onChange(of: isInspectorCrowding) { _, isCrowding in
                if isCrowding {
                    isRailChosen = true
                }
            }
        }

        @ViewBuilder
        private var section: some View {
            switch store.selectedTab {
            case .browse:
                BrowseTabView(store: store.scope(state: \.browse, action: \.browse))
            case .favorites:
                FavoritesView(store: store.scope(state: \.favorites, action: \.favorites))
            case .shared:
                SharedView(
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
