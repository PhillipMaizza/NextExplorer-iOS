import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import SampleData
import SwiftUI

private enum Constants {
    static let footerHorizontalPadding: CGFloat = .space16
    #if os(iOS)
        static let footerListInset: CGFloat = .space4
        static let footerRailInset: CGFloat = .space8 + .space2
    #else
        static let footerListInset: CGFloat = .zero
        static let footerRailInset: CGFloat = .zero
    #endif
}

/// The split view's sidebar on iPad and the Mac: the app's name, the sections, then the tip jar, help
/// and Settings, and the signed in account at the foot. Compact width uses the bottom tab bar instead.
struct MainTabSidebar: View {
    let store: StoreOf<MainTabFeature>
    @Environment(\.openURL) private var openURL
    @Environment(\.isSidebarRail) private var isRail
    @Environment(\.locale) private var locale
    #if os(macOS)
        @Environment(\.openSettings) private var openSettings
    #endif

    /// The sections this server offers: Trash only where the server has a trash.
    static func sections(showsTrash: Bool) -> [MainTabFeature.Tab] {
        let tabs: [MainTabFeature.Tab] = [.browse, .favorites, .shared, .downloads]
        return showsTrash ? tabs + [.trash] : tabs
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
        .id(locale)
        .regularChromeBackground()
        #if os(iOS)
            .ignoresSafeArea(.keyboard, edges: .bottom)
        #endif
    }

    private var sidebarFooter: some View {
        VStack(alignment: .leading, spacing: 0) {
            SidebarRow(title: L10n.TipJar.title, icon: IconKit.coffee, size: .regular, action: openTipJar)
            SidebarRow(title: L10n.Settings.rowSupport, icon: IconKit.help, size: .regular) {
                openURL(AppLinks.supportMail)
            }
            settingsRow
            sidebarProfile
                .padding(.top, .space16)
        }
        .padding(.leading, isRail ? Constants.footerRailInset : Constants.footerListInset)
        .padding(.horizontal, Constants.footerHorizontalPadding)
        .padding(.vertical, .space12)
    }

    private var settingsRow: some View {
        #if os(macOS)
            SidebarRow(
                title: L10n.Tab.settings,
                icon: IconKit.gearshape,
                size: .regular,
                shortcut: MacShortcutHint.settings
            ) {
                openSettings()
            }
        #else
            SidebarRow(
                title: L10n.Tab.settings,
                icon: IconKit.gearshape,
                isSelected: store.selectedTab == .settings,
                size: .regular
            ) {
                store.send(.tabSelected(.settings))
            }
            .accessibilityIdentifier(AccessibilityIdentifiers.Tab.settings)
        #endif
    }

    private func openTipJar() {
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
            store.settings.account.accountPanel.isOpen
        }

        private var sidebarProfile: some View {
            Button {
                store.send(.settings(.account(.accountPanelChanged(isAccountOpen ? .closed : .accounts))))
            } label: { accountLabel }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.Settings.sectionAccounts)
                .accessibilityValue(store.settings.activeAccount.displayName)
                .task { store.send(.settings(.security(.signInStatusRequested))) }
        }
    #else
        private var isAccountOpen: Bool {
            false
        }

        private var sidebarProfile: some View {
            SidebarAccountMenu(
                store: store.scope(state: \.settings, action: \.settings),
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
        serverURL: SampleServer.cloudURL,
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
