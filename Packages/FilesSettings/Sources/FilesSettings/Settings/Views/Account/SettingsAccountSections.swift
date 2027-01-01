import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesServerSettings
import FilesSupport
import Localization
import SwiftUI

private enum Constants {
    static let avatarSize: CGFloat = .size48
    static let profileRowSpacing: CGFloat = .space12
    static let chipHorizontalPadding: CGFloat = .space16
    static let chipVerticalPadding: CGFloat = .space8
}

// MARK: Account

struct SettingsAccountsSection: View {
    let store: StoreOf<SettingsFeature>
    @Environment(\.isSplitViewDetail) private var isSplitViewDetail
    @State private var card = AccountCardPhase.hidden

    var body: some View {
        if !isSplitViewDetail {
            Section {
                AccountHeroRow(account: store.activeAccount) { card = .switcher }
                    .disabled(store.account.isSigningOut)
                    .dsSheet(
                        isPresented: Binding(
                            get: { card.isShown },
                            set: { isShown in
                                if !isShown, card.isShown {
                                    card = .hidden
                                }
                            }
                        ),
                        onDismiss: finishPick
                    ) {
                        cardContent
                    }
            } header: {
                SettingsSectionHeader(L10n.Settings.sectionAccounts)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }

    private var cardContent: some View {
        SwitchAccountCard(
            accounts: store.accountRows,
            activeName: store.activeAccount.displayName,
            isSigningOut: store.account.isSigningOut,
            isAddingAccount: card == .addAccount,
            onClose: { card = .hidden },
            pick: { card = .picked($0) },
            onAddAccount: { card = .addAccount },
            onBack: { card = .switcher }
        )
    }

    private func finishPick() {
        guard case let .picked(pick) = card else { return }
        card = .hidden
        switch pick {
        case let .account(id): store.send(.account(.switchAccountButtonTapped(id)))
        case let .server(serverURL): store.send(.account(.addAccountButtonTapped(on: serverURL)))
        case let .remove(account): store.send(.account(.removeAccountButtonTapped(account)))
        case .signOut: store.send(.account(.signOutButtonTapped))
        }
    }
}

struct SettingsSignOutSection: View {
    let store: StoreOf<SettingsFeature>
    @Environment(\.isSplitViewDetail) private var isSplitViewDetail

    var body: some View {
        if !isSplitViewDetail {
            Section {
                DSNavigationRow(
                    title: store.account.isSigningOut ? L10n.Settings.signingOut : L10n.Settings.signOutButton,
                    icon: IconKit.signOut,
                    accessory: .none,
                    role: .destructive,
                    isLoading: store.account.isSigningOut
                ) {
                    store.send(.account(.signOutButtonTapped))
                }
                .animation(DSMotion.quickFade, value: store.account.isSigningOut)
            } footer: {
                SettingsVersionFooter(store: store)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }
}

private struct AccountHeroRow: View {
    let account: AccountSummary
    let onSwitch: () -> Void

    var body: some View {
        HStack(spacing: Constants.profileRowSpacing) {
            AccountIdentity(account: account, avatarSize: Constants.avatarSize, nameWeight: .bold)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.activeAccount)
                .accessibilityLabel(L10n.Settings.accountActiveLabel(account.displayName, account.serverHost))
                .accessibilityValue(account.adminBadgeValue)
            Spacer(minLength: .zero)
            Button(L10n.Settings.switchAccountButton, action: onSwitch)
                .type(.body3(.semibold), style: .primaryOnSurface)
                .padding(.horizontal, Constants.chipHorizontalPadding)
                .padding(.vertical, Constants.chipVerticalPadding)
                .background(Color.regularRow, in: Capsule())
                .buttonStyle(.plain)
        }
    }
}

public extension SettingsFeature.State {
    /// Every account to list. Falls back to one synthesized from the signed in user + server when
    /// the shared account list hasn't been populated yet (a fresh mount before the switcher
    /// refresh, or a preview), so the active account row, password change and sign out are always
    /// present. The active account shows the signed in user's current email over the one saved
    /// with its session, which can be stale or missing.
    var accountRows: [AccountSummary] {
        guard !accounts.isEmpty else { return [signedInAccount] }
        return accounts.map { account in
            guard account.isActive else { return account }
            var current = account
            current.email = user.email ?? account.email
            current.isAdmin = user.isAdmin
            return current
        }
    }

    var activeAccount: AccountSummary {
        accountRows.first(where: \.isActive) ?? signedInAccount
    }

    private var signedInAccount: AccountSummary {
        AccountSummary(
            id: SessionCredentials.accountID(serverURL: serverURL, username: user.username),
            username: user.username,
            serverURL: serverURL,
            isActive: true,
            email: user.email,
            isAdmin: user.isAdmin
        )
    }
}

// MARK: Server

/// The bound server, in its own section below the accounts (no header). The host is shown on the
/// account row, so it isn't repeated here. Everyone gets the read only Server page; admins also get
/// Branding. Hidden while searching.
struct SettingsProfileSection: View {
    let store: StoreOf<SettingsFeature>

    var body: some View {
        Section {
            DSNavigationRow(title: L10n.Settings.rowServer, icon: IconKit.server) {
                store.send(.pagesChanged(store.pages + [.serverInfo]))
            }
            .overlay(alignment: .trailing) {
                if store.serverInfo.showsOlderServerDot(on: .serverInfo) {
                    NewFilesDot()
                        .padding(.trailing, .space32)
                        .accessibilityHidden(true)
                }
            }
            if store.user.isAdmin {
                DSNavigationRow(title: SettingsCategory.branding.title, icon: SettingsCategory.branding.icon) {
                    store.send(.admin(.paneOpened(.branding)))
                }
                .disabled(store.account.isSigningOut)
            }
            SettingsClientCertificateRow(
                detail: store.security.clientCertificateDetail,
                isDisabled: store.account.isSigningOut
            ) { store.send(.security(.clientCertificateButtonTapped)) }
        }
        .listRowBackground(Color.backgroundSecondary)
    }
}

// MARK: Server admin

/// Admin only server config that isn't per user, in three groups: files, access and recovery,
/// monitoring. Each row pushes its own screen. Mirrors the web client's admin settings pages.
struct SettingsServerAdminSection: View {
    let store: StoreOf<SettingsFeature>

    var body: some View {
        if store.user.isAdmin {
            Section {
                DSNavigationRow(title: L10n.Settings.rowThumbnails, icon: IconKit.photo) {
                    store.send(.admin(.paneOpened(.thumbnails)))
                }
                DSNavigationRow(title: L10n.UploadSettings.navigationTitle, icon: IconKit.upload) {
                    store.send(.admin(.paneOpened(.uploads)))
                }
                gatedRow(.folderSize, icon: IconKit.folder, pane: .folderSize)
                DSNavigationRow(title: L10n.SearchIndexSettings.navigationTitle, icon: IconKit.search) {
                    store.send(.admin(.paneOpened(.searchIndex)))
                }
                DSNavigationRow(title: L10n.FfmpegSettings.navigationTitle, icon: IconKit.film) {
                    store.send(.admin(.paneOpened(.ffmpeg)))
                }
            } header: {
                AdminGroupHeader(title: L10n.Settings.sectionFiles)
            }
            .listRowBackground(Color.backgroundSecondary)
            Section {
                DSNavigationRow(title: L10n.Settings.rowAccessRules, icon: IconKit.shield) {
                    store.send(.admin(.paneOpened(.accessRules)))
                }
                gatedRow(.trash, icon: IconKit.delete, pane: .trash)
                gatedRow(.versions, icon: IconKit.archiveDocument, pane: .versions)
            } header: {
                AdminGroupHeader(title: L10n.Settings.adminGroupAccess)
            }
            .listRowBackground(Color.backgroundSecondary)
            Section {
                gatedRow(.activity, icon: IconKit.time, pane: .activity)
                DSNavigationRow(title: L10n.ServerTools.navigationTitle, icon: IconKit.gearshape) {
                    store.send(.admin(.paneOpened(.serverTools)))
                }
            } header: {
                AdminGroupHeader(title: L10n.Settings.adminGroupMonitoring)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }
}

private extension SettingsServerAdminSection {
    func gatedRow(
        _ category: SettingsCategory,
        icon: Image,
        pane: AdminSettingsFeature.AdminPane
    ) -> some View {
        let note = store.serverInfo.serverNote(for: category)
        return DSNavigationRow(
            title: category.title,
            icon: icon,
            accessory: note.map { .detail($0) } ?? .chevron
        ) {
            store.send(.admin(.paneOpened(pane)))
        }
        .disabled(note != nil)
    }
}

struct SettingsServerInfoSection: View {
    let store: StoreOf<SettingsFeature>

    var body: some View {
        let info = store.serverInfo
        if !info.missingFeatures.isEmpty {
            Section {
                DSNote(L10n.Settings.serverOlderNote, kind: .warning)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
        Section {
            DSNavigationRow(
                title: L10n.Settings.serverAddressRow,
                icon: IconKit.server,
                accessory: .detail(info.serverAddress)
            )
            if let version = info.serverVersion {
                DSNavigationRow(
                    title: L10n.Settings.serverVersionRow,
                    icon: IconKit.info,
                    accessory: .detail(version.description)
                )
            }
        }
        .listRowBackground(Color.backgroundSecondary)
        if !info.missingFeatures.isEmpty {
            Section {
                ForEach(info.missingFeatures, id: \.self) { requirement in
                    DSNavigationRow(
                        title: requirement.title,
                        icon: IconKit.info,
                        accessory: .detail(L10n.Settings.serverNeeds(requirement.neededVersion))
                    )
                }
            } header: {
                SettingsSectionHeader(L10n.Settings.serverNotAvailableHeader)
            } footer: {
                Text(L10n.Settings.serverNotAvailableFooter)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }
}

private struct AdminGroupHeader: View {
    let title: String

    var body: some View {
        DSFieldLabel(title)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: Server storage

/// One disk usage bar per volume: iOS's take on the web client's volume list. Only
/// present when the server reports `volumeUsage.enabled` and has returned volumes.
struct SettingsServerStorageSection: View {
    let store: StoreOf<SettingsFeature>

    var body: some View {
        if store.serverInfo.isVolumeUsageEnabled, !store.serverInfo.serverUsage.isEmpty {
            Section {
                ForEach(store.serverInfo.serverUsage) { row in
                    VStack(alignment: .leading, spacing: .space8) {
                        HStack {
                            Text(row.volume.name).type(.body2(.regular), style: .primaryOnSurface)
                            Spacer()
                            if let usage = row.usage, usage.isMeaningful {
                                Text(usage.usedCaption).type(.body3(.regular), style: .secondary)
                            } else if row.usage == nil {
                                DSSpinner(size: .small)
                            }
                        }
                        if let usage = row.usage, usage.isMeaningful {
                            DSUsageBar(fraction: usage.fraction)
                        }
                    }
                    .padding(.vertical, .space4)
                }
            } header: {
                SettingsSectionHeader(L10n.Settings.sectionServerStorage)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }
}

@MainActor
extension StorageUsage {
    var usedCaption: String {
        L10n.Settings.serverStorageUsed(
            FileSizeFormat.string(used),
            FileSizeFormat.string(capacity)
        )
    }
}

@MainActor
private func previewAccountSections(@ViewBuilder _ section: (StoreOf<SettingsFeature>) -> some View) -> some View {
    let store = StoreOf<SettingsFeature>(initialState: .preview) { EmptyReducer() }
    return DSGroupedList { section(store) }
}

#Preview("Accounts") {
    previewAccountSections { SettingsAccountsSection(store: $0) }
}

#Preview("Profile") {
    previewAccountSections { SettingsProfileSection(store: $0) }
}

#Preview("Server admin") {
    previewAccountSections { SettingsServerAdminSection(store: $0) }
}

#Preview("Server storage") {
    previewAccountSections { SettingsServerStorageSection(store: $0) }
}
