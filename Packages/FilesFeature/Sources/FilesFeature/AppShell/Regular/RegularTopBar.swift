#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct RegularTopBar: View {
        let store: StoreOf<MainTabFeature>
        let toggleSidebar: () -> Void
        var searchText: Binding<String>?

        private var searchPrompt: String {
            switch store.selectedTab {
            case .shared: L10n.Shared.searchPrompt
            case .trash: L10n.Trash.searchPrompt
            default: L10n.Spotlight.placeholder
            }
        }

        var body: some View {
            HStack(spacing: ToolbarMetrics.gap) {
                button(IconKit.macToolbarSidebar, label: L10n.Menu.toggleSidebar, action: toggleSidebar)
                button(IconKit.macToolbarBack, label: L10n.Common.back) { store.send(.backRequested) }
                    .disabled(!store.canGoBack)
                button(IconKit.macToolbarForward, label: L10n.Menu.forward) { store.send(.forwardRequested) }
                    .disabled(!store.canGoForward)
                button(IconKit.macToolbarUp, label: L10n.Menu.enclosingFolder) {
                    store.send(.enclosingFolderRequested)
                }
                .disabled(!store.canGoUp)
                TopBarSearch(text: searchText, prompt: searchPrompt) {}
            }
            .padding(.vertical, .space8)
            .padding(.trailing, PaneInset.card)
            .accessibilityElement(children: .contain)
        }

        private func button(_ icon: Image, label: String, action: @escaping () -> Void) -> some View {
            Button(action: action) { icon.toolbarGlyph() }
                .buttonStyle(.toolbarCircle)
                .accessibilityLabelWithTooltip(label)
        }
    }

    @MainActor
    private func previewTopBar(selectedTab: MainTabFeature.Tab, searchText: Binding<String>?) -> some View {
        var state = MainTabFeature.State(
            serverURL: URL(string: "https://cloud.example.com") ?? URL(fileURLWithPath: "/"),
            user: User.preview
        )
        state.selectedTab = selectedTab
        return RegularTopBar(
            store: Store(initialState: state) { MainTabFeature() },
            toggleSidebar: {},
            searchText: searchText
        )
        .padding(.leading, PaneInset.card)
        .frame(width: 900)
        .background(Color.macChrome)
    }

    #Preview("Top bar, Trash search") {
        previewTopBar(selectedTab: .trash, searchText: .constant(""))
    }

    #Preview("Top bar, typed") {
        previewTopBar(selectedTab: .shared, searchText: .constant("report"))
    }

    #Preview("Top bar, no search") {
        previewTopBar(selectedTab: .downloads, searchText: nil)
    }
#endif
