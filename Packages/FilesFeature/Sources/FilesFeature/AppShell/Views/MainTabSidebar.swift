import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let footerHorizontalPadding: CGFloat = .space16
}

/// The split view's sidebar on iPad and the Mac: the app's name, the sections, then the tip jar, help
/// and Settings, and the signed in account at the foot. Compact width uses the bottom tab bar instead.
struct MainTabSidebar: View {
    let store: StoreOf<MainTabFeature>
    @Environment(\.openURL) private var openURL
    #if os(macOS)
        @Environment(\.openSettings) private var openSettings
        @Environment(\.isMacAccountPanelShown) private var isAccountPanelShown
    #endif

    /// The tab bar's identifiers, so a sidebar row is the same destination to VoiceOver and UI tests.
    static func identifier(for tab: MainTabFeature.Tab) -> String {
        switch tab {
        case .browse: AccessibilityIdentifiers.Tab.browse
        case .favorites: AccessibilityIdentifiers.Tab.favorites
        case .shared: AccessibilityIdentifiers.Tab.shared
        case .downloads: AccessibilityIdentifiers.Tab.downloads
        case .settings: AccessibilityIdentifiers.Tab.settings
        case .trash: AccessibilityIdentifiers.Tab.trash
        }
    }

    static var sectionItems: [(tab: MainTabFeature.Tab, title: String, icon: Image)] {
        [
            (.browse, L10n.Tab.browse, IconKit.tabBrowse),
            (.favorites, L10n.Tab.favorites, IconKit.tabFavorites),
            (.shared, L10n.Tab.shared, IconKit.tabShare),
            (.downloads, L10n.Tab.offline, IconKit.tabDownloads),
        ]
    }

    /// The sections this server offers: Trash only where the server has a trash.
    static func sectionItems(showsTrash: Bool) -> [(tab: MainTabFeature.Tab, title: String, icon: Image)] {
        showsTrash ? sectionItems + [(.trash, L10n.Trash.title, IconKit.delete)] : sectionItems
    }

    var body: some View {
        VStack(spacing: 0) {
            SidebarSections(store: store)
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, .zero)
            #if os(iOS)
                .contentMargins(.top, .zero, for: .scrollContent)
            #endif
            sidebarFooter
        }
        .macChromeBackground()
        #if os(iOS)
            .ignoresSafeArea(.keyboard, edges: .bottom)
        #endif
    }

    private var sidebarFooter: some View {
        VStack(alignment: .leading, spacing: 0) {
            SidebarRow(title: L10n.TipJar.title, icon: IconKit.macSidebarCoffee, size: .regular, action: openTipJar)
            SidebarRow(title: L10n.Settings.rowSupport, icon: IconKit.macSidebarHelp, size: .regular) {
                openURL(AppLinks.supportMail)
            }
            settingsRow
            sidebarProfile
                .padding(.top, .space16)
        }
        .padding(.horizontal, Constants.footerHorizontalPadding)
        .padding(.vertical, .space12)
    }

    private var settingsRow: some View {
        #if os(macOS)
            SidebarRow(
                title: L10n.Tab.settings,
                icon: IconKit.macSidebarSettings,
                size: .regular,
                shortcut: MacShortcutHint.settings
            ) {
                openSettings()
            }
        #else
            SidebarRow(
                title: L10n.Tab.settings,
                icon: IconKit.macSidebarSettings,
                isSelected: store.selectedTab == .settings,
                size: .regular
            ) {
                store.send(.tabSelected(.settings))
            }
            .accessibilityIdentifier(AccessibilityIdentifiers.Tab.settings)
        #endif
    }

    /// The Mac's main window hosts the tip jar; on iPad it is Settings, so the jar opens there.
    private func openTipJar() {
        #if os(iOS)
            store.send(.tabSelected(.settings))
        #endif
        store.send(.settings(.tipJarButtonTapped))
    }

    private var accountLabel: some View {
        SidebarAccountLabel(
            displayName: store.settings.activeAccount.displayName,
            server: store.settings.activeAccount.serverSubtitle,
            isOpen: isAccountOpen
        )
    }

    #if os(macOS)
        private var isAccountOpen: Bool {
            isAccountPanelShown.wrappedValue
        }

        private var sidebarProfile: some View {
            Button { isAccountPanelShown.wrappedValue.toggle() } label: { accountLabel }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.Settings.sectionAccounts)
                .accessibilityValue(store.settings.activeAccount.displayName)
                .task { store.send(.settings(.signInStatusRequested)) }
        }
    #else
        private var isAccountOpen: Bool {
            false
        }

        private var sidebarProfile: some View {
            SidebarAccountMenu(
                store: store.scope(state: \.settings, action: \.settings),
                onChangePassword: {
                    store.send(.tabSelected(.settings))
                    store.send(.settings(.changePasswordButtonTapped))
                },
                revealSettings: {
                    store.send(.tabSelected(.settings))
                }
            ) {
                accountLabel
            }
        }
    #endif
}

@MainActor
private func previewSidebar(selectedTab: MainTabFeature.Tab = .browse, isRail: Bool = false) -> some View {
    var state = MainTabFeature.State(
        serverURL: URL(string: "https://cloud.example.com") ?? URL(fileURLWithPath: "/"),
        user: User.preview
    )
    state.selectedTab = selectedTab
    let store = Store(initialState: state) { MainTabFeature() } withDependencies: {
        $0.filesClient = .previewValue
    }
    return MainTabSidebar(store: store)
        .environment(\.isSidebarRail, isRail)
        .frame(width: isRail ? SidebarRail.width : SidebarWidth.ideal)
}

#Preview("Browse") {
    previewSidebar()
}

#Preview("Settings") {
    previewSidebar(selectedTab: .settings)
}

#Preview("Rail") {
    previewSidebar(selectedTab: .downloads, isRail: true)
}
