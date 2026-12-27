import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesServerSettings
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

// MARK: Account

struct SettingsAccountsSection: View {
    let store: StoreOf<SettingsFeature>
    @Environment(\.isSplitViewDetail) private var isSplitViewDetail

    private var isExpanded: Bool {
        store.account.disclosure == .expanded
    }

    private func toggleDisclosure() {
        store.send(.account(.accountsDisclosureToggled), animation: DSMotion.listDiff)
    }

    var body: some View {
        if !isSplitViewDetail {
            Section {
                AccountHeroRow(
                    account: store.activeAccount,
                    badge: store.accountBadge,
                    disclosure: store.account.disclosure,
                    isSwitching: store.account.isSwitching,
                    onToggle: toggleDisclosure,
                    onServer: { store.send(.pagesChanged(store.pages + [.serverInfo])) },
                    showsOlderServerDot: store.serverInfo.showsOlderServerDot(on: .serverInfo)
                )
                .disabled(store.account.isBusy)
                .dsSheet(
                    isPresented: .shown(store.account.card.isShown) {
                        store.send(.account(.accountCardSheetDismissed))
                    },
                    onDismiss: { store.send(.account(.accountCardSheetDidDismiss)) }
                ) {
                    AddAccountSheet(
                        accounts: store.accountRows,
                        onClose: { store.send(.account(.accountCardClosed)) },
                        choose: { store.send(.account(.accountCardServerChosen($0))) }
                    )
                }
                if isExpanded {
                    ForEach(store.otherAccounts) { account in
                        OtherAccountRow(account: account) {
                            store.send(.account(.switchAccountRequested(account)))
                        } onRemove: {
                            store.send(.account(.removeAccountButtonTapped(account)))
                        }
                    }
                    AddAccountRow { store.send(.account(.accountCardAddAccountTapped)) }
                        .disabled(store.account.isBusy)
                }
            } header: {
                SettingsSectionHeader(L10n.Settings.sectionAccounts)
            }
            .listRowBackground(Color.backgroundSecondary)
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

    var otherAccounts: [AccountSummary] {
        accountRows.filter { !$0.isActive }
    }

    internal var accountBadge: AccountBadge? {
        switch otherAccounts.count {
        case 0: nil
        case 1: otherAccounts.first.map(AccountBadge.account)
        default: .others(otherAccounts.count)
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
                gatedRow(.folderSize, icon: IconKit.folderSize, pane: .folderSize)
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
                DSNavigationRow(title: L10n.Settings.rowAccessRules, icon: IconKit.accessRules) {
                    store.send(.admin(.paneOpened(.accessRules)))
                }
                gatedRow(.trash, icon: IconKit.delete, pane: .trash)
                gatedRow(.versions, icon: IconKit.versions, pane: .versions)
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
            subtitle: note,
            icon: icon,
            accessory: note == nil ? .chevron : .none,
            role: note == nil ? .standard : .unavailable,
            action: note == nil ? { store.send(.admin(.paneOpened(pane))) } : nil
        )
    }
}

struct SettingsServerInfoSection: View {
    let store: StoreOf<SettingsFeature>

    var body: some View {
        let info = store.serverInfo
        if !info.missingFeatures.isEmpty {
            Section {} header: {
                DSNote(L10n.Settings.serverOlderNote(info.neededVersion), kind: .warning)
                    .textCase(nil)
                    .padding(.horizontal, -ListSectionMetrics.headerInset)
            }
        }
        Section {
            DSNavigationRow(
                title: L10n.Settings.serverAddressRow,
                icon: IconKit.web,
                accessory: .detail(info.serverAddress)
            )
            if let version = info.serverVersion {
                DSNavigationRow(
                    title: L10n.Settings.serverVersionRow,
                    icon: IconKit.info,
                    accessory: .detail(version.description)
                )
            }
            if store.user.isAdmin {
                DSNavigationRow(title: L10n.Settings.rowBranding, icon: SettingsCategory.branding.icon) {
                    store.send(.admin(.paneOpened(.branding)))
                }
                .disabled(store.account.isSigningOut)
            }
            SettingsClientCertificateRow(
                name: store.security.clientCertificateName,
                detail: store.security.clientCertificateDetail,
                isDisabled: store.account.isSigningOut
            ) { store.send(.security(.clientCertificateButtonTapped)) }
            if info.certificate.isAvailable {
                ServerCertificateRow(
                    phase: info.certificate.phase,
                    actions: store.scope(state: \.serverInfo.certificate, action: \.serverInfo.certificate).actions
                )
            }
        }
        .listRowBackground(Color.backgroundSecondary)
        if !info.reportedFeatures.isEmpty {
            Section {
                ForEach(info.reportedFeatures) { feature in
                    DSNavigationRow(
                        title: feature.kind.title,
                        icon: feature.kind.icon,
                        accessory: .detail(feature.isOn ? L10n.Common.on : L10n.Common.off)
                    )
                }
            } header: {
                AdminGroupHeader(title: L10n.Settings.serverFeaturesHeader)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
        if !info.missingFeatures.isEmpty {
            Section {
                ForEach(info.missingFeatures, id: \.self) { requirement in
                    DSNavigationRow(
                        title: requirement.title,
                        icon: requirement.icon,
                        accessory: .detail(L10n.Settings.serverNeeds(requirement.neededVersion))
                    )
                }
            } header: {
                SettingsSectionHeader(L10n.Settings.serverNotAvailableHeader)
            } footer: {
                Text(L10n.Settings.serverNotAvailableFooter)
                    .listFooterEdge()
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }
}

private struct AdminGroupHeader: View {
    let title: String

    var body: some View {
        DSFieldLabel(title)
            .listTitleEdge()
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
                DSFieldLabel(L10n.Settings.sectionServerStorage)
                    .listTitleEdge()
                    .accessibilityAddTraits(.isHeader)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }
}

@MainActor
extension StorageUsage {
    var usedCaption: String {
        L10n.Settings.serverStorageUsed(
            FileSizeFormat.rounded(used),
            FileSizeFormat.rounded(capacity)
        )
    }
}

@MainActor
private func previewAccountSections(
    _ state: SettingsFeature.State = .preview,
    @ViewBuilder _ section: (StoreOf<SettingsFeature>) -> some View
) -> some View {
    let store = StoreOf<SettingsFeature>(initialState: state) { EmptyReducer() }
    return DSGroupedList { section(store) }
}

#Preview("One account") {
    previewAccountSections(.previewAccounts(count: 1)) { SettingsAccountsSection(store: $0) }
}

#Preview("One account, open") {
    previewAccountSections(.previewAccounts(count: 1, isExpanded: true)) { SettingsAccountsSection(store: $0) }
}

#Preview("Two accounts") {
    previewAccountSections(.previewAccounts(count: 2)) { SettingsAccountsSection(store: $0) }
}

#Preview("Two accounts, open") {
    previewAccountSections(.previewAccounts(count: 2, isExpanded: true)) { SettingsAccountsSection(store: $0) }
}

#Preview("Three accounts") {
    previewAccountSections(.previewAccounts(count: 3)) { SettingsAccountsSection(store: $0) }
}

#Preview("Three accounts, open, dark") {
    previewAccountSections(.previewAccounts(count: 3, isExpanded: true)) { SettingsAccountsSection(store: $0) }
        .preferredColorScheme(.dark)
}

#Preview("Server") {
    previewAccountSections { SettingsServerInfoSection(store: $0) }
}

#Preview("Server admin") {
    previewAccountSections { SettingsServerAdminSection(store: $0) }
}

#Preview("Server storage") {
    previewAccountSections { SettingsServerStorageSection(store: $0) }
}
