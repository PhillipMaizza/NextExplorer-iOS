import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import SampleData
import SwiftUI

struct SidebarSections: View {
    let store: StoreOf<MainTabFeature>
    #if os(macOS)
        @Environment(\.openWindow) private var openWindow
    #endif

    private static func shortcutHint(for tab: MainTabFeature.Tab) -> String? {
        guard let index = MainTabSidebar.sections(showsTrash: true).firstIndex(of: tab)
        else { return nil }
        return MacShortcutHint.tab(index + 1)
    }

    private var identity: some View {
        #if os(macOS)
            SidebarIdentity { openWindow(id: RegularAboutView.windowID) }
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

    private func row(_ tab: MainTabFeature.Tab) -> some View {
        let hasNewFiles = tab == .downloads && store.unseenOfflineFiles > 0
        let isSelected = store.selectedTab == tab
        return SidebarRow(
            title: tab.title,
            icon: tab.macSidebarIcon,
            isSelected: isSelected,
            size: .regular,
            shortcut: Self.shortcutHint(for: tab),
            hasDot: hasNewFiles
        ) {
            store.send(.tabSelected(tab))
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .accessibilityValue(hasNewFiles ? L10n.Offline.newFilesBadge : "")
        .accessibilityIdentifier(tab.accessibilityIdentifier)
    }

    var body: some View {
        List {
            identity
            ForEach(MainTabSidebar.sections(showsTrash: store.browse.root.isTrashAvailable), id: \.self) { tab in
                row(tab)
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
}

@MainActor
private func previewSections(selectedTab: MainTabFeature.Tab) -> some View {
    var state = MainTabFeature.State(
        serverURL: SampleServer.cloudURL,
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
