import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

/// A page the Settings root pushes: a section with more than one row, or the single screen a one
/// row section stands for (Licenses).
public enum SettingsPage: Hashable, Sendable {
    case general
    case display
    case folders
    case sharedFiles
    case storage
    case offline
    case administration
    case serverInfo
    case licenses
}

extension SettingsPage {
    var title: String {
        switch self {
        case .general: SettingsMenuEntry.general.title
        case .display: SettingsMenuEntry.display.title
        case .folders: SettingsMenuEntry.folders.title
        case .sharedFiles: SettingsMenuEntry.sharedFiles.title
        case .storage: SettingsMenuEntry.storage.title
        case .offline: SettingsMenuEntry.offline.title
        case .administration: SettingsMenuEntry.administration.title
        case .serverInfo: L10n.Settings.rowServer
        case .licenses: L10n.Settings.rowOpenSourceLicenses
        }
    }
}

/// One row of the Settings menu, named after its section. A section with several rows opens a page
/// of them; a section with a single row does that row's job straight away.
enum SettingsMenuEntry: CaseIterable {
    case general
    case display
    case folders
    case sharedFiles
    case storage
    case offline
    case administration
    case users
    case licenses

    var title: String {
        switch self {
        case .general: L10n.Settings.sectionGeneral
        case .display: L10n.Settings.sectionDisplay
        case .folders: L10n.Settings.sectionFolders
        case .sharedFiles: L10n.Settings.uploadDefaultsRow
        case .storage: L10n.Settings.sectionStorage
        case .offline: L10n.Offline.sectionTitle
        case .administration: L10n.Settings.sectionAdmin
        case .users: L10n.Settings.rowUserManagement
        case .licenses: L10n.Licenses.navigationTitle
        }
    }

    var icon: Image {
        switch self {
        case .general: IconKit.gearshape
        case .display: IconKit.paintbrush
        case .folders: IconKit.folder
        case .sharedFiles: IconKit.share
        case .storage: IconKit.drive
        case .offline: IconKit.availableOffline
        case .administration: IconKit.serverRack
        case .users: IconKit.people
        case .licenses: IconKit.kindCode
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .general: AccessibilityIdentifiers.Settings.page(.general)
        case .display: AccessibilityIdentifiers.Settings.page(.display)
        case .folders: AccessibilityIdentifiers.Settings.page(.folders)
        case .sharedFiles: AccessibilityIdentifiers.Settings.page(.sharedFiles)
        case .storage: AccessibilityIdentifiers.Settings.page(.storage)
        case .offline: AccessibilityIdentifiers.Settings.page(.offline)
        case .administration: AccessibilityIdentifiers.Settings.page(.administration)
        case .users: AccessibilityIdentifiers.Settings.page(.users)
        case .licenses: AccessibilityIdentifiers.Settings.page(.licenses)
        }
    }
}

enum SettingsMenuGroup: CaseIterable {
    case app
    case files
    case administration

    var title: String {
        switch self {
        case .app: L10n.Settings.groupApp
        case .files: L10n.Settings.sectionFiles
        case .administration: L10n.Settings.groupAdministration
        }
    }

    var entries: [SettingsMenuEntry] {
        switch self {
        case .app: [.general, .display]
        case .files: [.folders, .sharedFiles, .storage, .offline]
        case .administration: [.administration, .users]
        }
    }
}

extension EnvironmentValues {
    /// True on a Settings page that shows one section: its title is the page title, so the section
    /// leaves its own header out.
    @Entry var isSettingsSubpage = false
}

/// The header every Settings section uses; empty on a single section page.
struct SettingsSectionHeader: View {
    let title: String
    @Environment(\.isSettingsSubpage) private var isSettingsSubpage

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        if !isSettingsSubpage {
            DSFieldLabel(title)
                .listTitleEdge()
                .accessibilityAddTraits(.isHeader)
        }
    }
}

/// The Settings menu: every section as one row, then the app's own rows with the footer under them. Admin only rows
/// show for an admin.
struct SettingsMenuSection: View {
    let store: StoreOf<SettingsFeature>
    let onOpen: (SettingsPage) -> Void

    var body: some View {
        ForEach(
            SettingsMenuGroup.allCases.filter { $0 != .administration || store.user.isAdmin },
            id: \.self
        ) { group in
            Section {
                ForEach(group.entries, id: \.self, content: row)
            } header: {
                SettingsSectionHeader(group.title)
            }
            .settingsRowBackground()
        }
        SupportSettingsSection(filter: SettingsSearchFilter(query: ""))
        LegalSettingsSection(filter: SettingsSearchFilter(query: "")) { row(.licenses) }
    }

    private func row(_ entry: SettingsMenuEntry) -> some View {
        DSNavigationRow(title: entry.title, icon: entry.icon) {
            open(entry)
        }
        .accessibilityIdentifier(entry.accessibilityIdentifier)
    }

    private func open(_ entry: SettingsMenuEntry) {
        switch entry {
        case .general: onOpen(.general)
        case .display: onOpen(.display)
        case .folders: onOpen(.folders)
        case .sharedFiles: onOpen(.sharedFiles)
        case .storage: onOpen(.storage)
        case .offline:
            if store.isOfflineOnItsOwnPage {
                onOpen(.offline)
            } else {
                store.send(.offline(.offlineDownloadButtonTapped))
            }
        case .administration: onOpen(.administration)
        case .users: store.send(.admin(.paneOpened(.users)))
        case .licenses: onOpen(.licenses)
        }
    }
}

struct SettingsSubpage<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        DSGroupedList {
            content
        }
        .scrollContentBackground(.hidden)
        .settingsSectionSpacing()
        .backgroundGradient(bottomEdge: .faded)
        .environment(\.isSettingsSubpage, true)
        .navigationTitle(title)
        #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

#Preview("Menu, admin") {
    NavigationStack {
        DSGroupedList {
            SettingsMenuSection(store: .settingsMenuPreview(isAdmin: true), onOpen: { _ in })
        }
        .backgroundGradient(bottomEdge: .faded)
    }
}

#Preview("Menu, not an admin") {
    NavigationStack {
        DSGroupedList {
            SettingsMenuSection(store: .settingsMenuPreview(isAdmin: false), onOpen: { _ in })
        }
        .backgroundGradient(bottomEdge: .faded)
    }
}

#Preview("General page") {
    NavigationStack {
        SettingsSubpage(title: L10n.Settings.sectionGeneral) {
            GeneralSettingsSection(store: .settingsMenuPreview(isAdmin: false), filter: SettingsSearchFilter(query: ""))
        }
    }
}

private extension StoreOf<SettingsFeature> {
    static func settingsMenuPreview(isAdmin: Bool) -> StoreOf<SettingsFeature> {
        Store(initialState: SettingsFeature.State(
            serverURL: SampleServer.exampleURL,
            user: User(
                id: "1",
                username: "demo",
                email: "demo@example.com",
                displayName: "Demo",
                roles: isAdmin ? [UserRole.admin] : []
            )
        )) {
            SettingsFeature()
        }
    }
}

private struct SettingsRowBackground: ViewModifier {
    @Environment(\.isRegularLayout) private var isRegularLayout
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.listRowBackground(colorScheme.surfaceFill(isRegular: isRegularLayout))
    }
}

extension View {
    func settingsRowBackground() -> some View {
        modifier(SettingsRowBackground())
    }

    func settingsSectionSpacing() -> some View {
        #if os(iOS)
            modifier(SettingsSectionSpacing())
        #else
            self
        #endif
    }
}

#if os(iOS)
    private struct SettingsSectionSpacing: ViewModifier {
        @Environment(\.isRegularLayout) private var isRegularLayout
        @Environment(\.isSettingsSubpage) private var isSettingsSubpage

        private var spacing: ListSectionSpacing {
            if isRegularLayout { return .custom(.space40) }
            return isSettingsSubpage ? .custom(.space32) : .default
        }

        func body(content: Content) -> some View {
            content.listSectionSpacing(spacing)
        }
    }
#endif
