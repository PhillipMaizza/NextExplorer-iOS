import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesServerSettings
import FilesSupport
import FolderPickerFeature
import Localization
import SwiftUI

private enum Metrics {
    static let avatarSize: CGFloat = .size32
    static let accountRowHeight: CGFloat = .size56
}

/// The Accounts tab: every signed in account, the chosen one's details below it, and for the
/// active account its security and Shared Files settings.
struct RegularAccountsSettingsTab: View {
    let store: StoreOf<SettingsFeature>
    @State private var selectedID: String?

    private var selectedAccount: AccountSummary {
        store.accountRows.first { $0.id == selectedID } ?? store.activeAccount
    }

    var body: some View {
        FormPage {
            FormGroup {
                ForEach(store.accountRows) { account in
                    RegularAccountRow(
                        store: store,
                        account: account,
                        isSelected: account.id == selectedAccount.id
                    ) {
                        selectedID = account.id
                    }
                }
            }
            if selectedAccount.isActive {
                FormColumns {
                    detailsGroup(selectedAccount)
                } trailing: {
                    VStack(spacing: .space24) {
                        RegularSecuritySection(store: store)
                        RegularUploadDefaultsSection(
                            store: store.scope(state: \.uploadDefaults, action: \.uploadDefaults)
                        )
                    }
                }
            } else {
                detailsGroup(selectedAccount)
            }
            accountActions(selectedAccount)
        }
        .sheet(item: Bindable(store).scope(
            state: \.uploadDefaults.folderPicker,
            action: \.uploadDefaults.folderPicker
        )) { pickerStore in
            DestinationPickerView(store: pickerStore)
        }
        .task { store.send(.security(.signInStatusRequested)) }
        .onChange(of: store.accounts.map(\.id)) { _, ids in
            if let selectedID, !ids.contains(selectedID) {
                self.selectedID = nil
            }
        }
    }

    private func detailsGroup(_ account: AccountSummary) -> some View {
        FormGroup(account.displayName) {
            RegularValueRow(L10n.MacSettings.username, account.username)
            if account.isActive {
                if let email = store.user.email, !email.isEmpty {
                    RegularValueRow(L10n.MacSettings.email, email)
                }
                RegularValueRow(
                    L10n.MacSettings.role,
                    store.user.isAdmin ? L10n.MacSettings.roleAdmin : L10n.UserDetail.roleMember
                )
            }
            RegularValueRow(L10n.MacSettings.status, L10n.MacSettings.statusSignedIn)
            RegularValueRow(L10n.Settings.rowServer, account.serverHost)
        }
    }

    private func accountActions(_ account: AccountSummary) -> some View {
        HStack(spacing: .space8) {
            if !account.isActive {
                Button(L10n.Settings.switchAccountButton) {
                    store.send(.account(.switchAccountButtonTapped(account.id)))
                }
                .buttonStyle(.ds(.tertiary))
            }
            Button(L10n.MacSettings.signOut, role: .destructive) {
                store.send(
                    account.isActive
                        ? .account(.signOutButtonTapped)
                        : .account(.removeAccountButtonTapped(account))
                )
            }
            .buttonStyle(.ds(.secondary))
        }
        .disabled(store.account.isSigningOut)
    }
}

private struct RegularAccountRow: View {
    let store: StoreOf<SettingsFeature>
    let account: AccountSummary
    let isSelected: Bool
    let onSelect: () -> Void
    @State private var isHovered = false

    var body: some View {
        FormRow {
            HStack(spacing: .space12) {
                AvatarView.person(account.displayName, size: Metrics.avatarSize)
                VStack(alignment: .leading, spacing: .space2) {
                    HStack(spacing: .space8) {
                        Text(account.displayName)
                            .type(.body2(.semibold))
                            .lineLimit(1)
                        if account.isAdmin {
                            DSChip.admin()
                        }
                    }
                    if let server = account.serverSubtitle {
                        Text(server)
                            .type(.body3(.regular), style: .secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
        } control: {
            if account.isActive {
                DSChip(text: L10n.Settings.badgeActive, tone: .green)
            } else if !isSelected {
                Button(L10n.Settings.switchAccountButton) {
                    store.send(.account(.switchAccountButtonTapped(account.id)))
                }
                .buttonStyle(.ds(.tertiary, size: .small))
                .fixedSize()
            }
        }
        .frame(minHeight: Metrics.accountRowHeight)
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                    .fill(Color.regularSelection)
                    .elevation(.level1, isHovered: isHovered)
                    .padding(.space4)
            }
        }
        .regularSelectable(isSelected: isSelected, onSelect: onSelect)
        .onHover { isHovered = $0 }
        .accessibilityLabel(
            account.isActive
                ? L10n.Settings.accountActiveLabel(account.displayName, account.serverHost)
                : L10n.Common.pair(account.displayName, account.serverHost)
        )
        .accessibilityActions {
            if !account.isActive {
                Button(L10n.MacSettings.switchAccount) {
                    store.send(.account(.switchAccountButtonTapped(account.id)))
                }
            }
        }
        .contextMenu {
            if !account.isActive {
                Button(L10n.MacSettings.switchAccount) {
                    store.send(.account(.switchAccountButtonTapped(account.id)))
                }
                Button(L10n.MacSettings.signOut, role: .destructive) {
                    store.send(.account(.removeAccountButtonTapped(account)))
                }
            }
        }
        .disabled(store.account.isSigningOut)
    }
}

#Preview("Accounts") {
    @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []
    $accounts.withLock {
        $0 = [
            AccountSummary(
                id: "a",
                username: User.preview.username,
                serverURL: URL(string: "https://home.example.com") ?? URL(fileURLWithPath: "/"),
                isActive: true
            ),
            AccountSummary(
                id: "b",
                username: "work",
                serverURL: URL(string: "https://files.acme.example.net") ?? URL(fileURLWithPath: "/"),
                isActive: false
            ),
        ]
    }
    return RegularAccountsSettingsTab(store: Store(initialState: .preview) { SettingsFeature() })
        .previewCanvas(.settingsWindow)
}
