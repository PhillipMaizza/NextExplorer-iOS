import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct SidebarSections: View {
    let store: StoreOf<MainTabFeature>
    #if os(macOS)
        @Environment(\.openWindow) private var openWindow
    #endif

    private static func shortcutHint(for tab: MainTabFeature.Tab) -> String? {
        guard let index = MainTabSidebar.sectionItems(showsTrash: true).firstIndex(where: { $0.tab == tab })
        else { return nil }
        return MacShortcutHint.tab(index + 1)
    }

    private var identity: some View {
        #if os(macOS)
            SidebarIdentity { openWindow(id: MacAboutView.windowID) }
                .selectionDisabled()
                .listRowSeparator(.hidden)
        #else
            SidebarIdentity()
                .selectionDisabled()
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        #endif
    }

    private func row(_ item: (tab: MainTabFeature.Tab, title: String, icon: Image)) -> some View {
        let hasNewFiles = item.tab == .downloads && store.hasUnseenOfflineFiles
        let isSelected = store.selectedTab == item.tab
        return SidebarRow(
            title: item.title,
            icon: Self.macIcon(for: item.tab),
            isSelected: isSelected,
            size: .regular,
            shortcut: Self.shortcutHint(for: item.tab),
            hasDot: hasNewFiles
        ) {
            store.send(.tabSelected(item.tab))
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .accessibilityValue(hasNewFiles ? L10n.Offline.newFilesBadge : "")
        .accessibilityIdentifier(MainTabSidebar.identifier(for: item.tab))
    }

    var body: some View {
        List {
            identity
            ForEach(
                MainTabSidebar.sectionItems(showsTrash: store.browse.root.isTrashAvailable),
                id: \.tab
            ) { item in
                row(item)
            }
        }
        #if os(macOS)
        .background {
            Button(L10n.Tab.offline) { store.send(.tabSelected(.downloads)) }
                .keyboardShortcut("4")
                .opacity(0)
                .accessibilityHidden(true)
            if store.browse.root.isTrashAvailable {
                Button(L10n.Trash.title) { store.send(.tabSelected(.trash)) }
                    .keyboardShortcut("5")
                    .opacity(0)
                    .accessibilityHidden(true)
            }
        }
        #endif
    }

    private static func macIcon(for tab: MainTabFeature.Tab) -> Image {
        switch tab {
        case .browse: IconKit.macSidebarBrowse
        case .favorites: IconKit.macSidebarFavorites
        case .shared: IconKit.macSidebarShared
        case .downloads: IconKit.macSidebarOffline
        case .settings: IconKit.macSidebarSettings
        case .trash: IconKit.macSidebarTrash
        }
    }
}

@MainActor
private func previewSections(selectedTab: MainTabFeature.Tab) -> some View {
    var state = MainTabFeature.State(
        serverURL: URL(string: "https://cloud.example.com") ?? URL(fileURLWithPath: "/"),
        user: User.preview
    )
    state.selectedTab = selectedTab
    return SidebarSections(store: Store(initialState: state) { MainTabFeature() })
        .listStyle(.sidebar)
        .frame(width: SidebarWidth.ideal, height: SidebarWidth.ideal)
}

#Preview("Sections, Browse") {
    previewSections(selectedTab: .browse)
}

#Preview("Sections, Offline") {
    previewSections(selectedTab: .downloads)
}

#Preview("Sections, rail") {
    previewSections(selectedTab: .downloads)
        .environment(\.isSidebarRail, true)
        .frame(width: SidebarRail.width)
}
