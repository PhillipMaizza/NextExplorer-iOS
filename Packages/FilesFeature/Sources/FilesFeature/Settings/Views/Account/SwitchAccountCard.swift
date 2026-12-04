import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let avatarSize: CGFloat = .size36
    static let rowHeight: CGFloat = 60
}

enum AccountCardPhase: Equatable {
    case hidden
    case switcher
    case addAccount
    case picked(Pick)

    enum Pick: Equatable {
        case account(AccountSummary.ID)
        case server(URL?)
        case remove(AccountSummary)
        case signOut
    }

    var isShown: Bool {
        self == .switcher || self == .addAccount
    }
}

struct SwitchAccountCard: View {
    let accounts: [AccountSummary]
    let activeName: String
    let isSigningOut: Bool
    let onClose: () -> Void
    let pick: (AccountCardPhase.Pick) -> Void
    let onAddAccount: () -> Void

    var body: some View {
        DSDynamicHeightSheet {
            VStack(spacing: .space16) {
                DSSheetHeader(
                    icon: IconKit.account,
                    title: L10n.MacSettings.switchAccountHeader,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: onClose
                )
                VStack(spacing: .zero) {
                    ForEach(accounts) { account in
                        row(account)
                        Divider()
                    }
                    CardActionRow(
                        icon: IconKit.plus,
                        title: L10n.Settings.addAccount,
                        tint: .accentText,
                        action: onAddAccount
                    )
                }
                .dsCard(padding: .zero)
                CardActionRow(
                    icon: IconKit.signOut,
                    title: L10n.Settings.signOutOfAccount(activeName),
                    tint: .negativeText
                ) {
                    pick(.signOut)
                }
                .dsCard(padding: .zero)
            }
            .padding(.space24)
            .disabled(isSigningOut)
        }
    }

    private func row(_ account: AccountSummary) -> some View {
        Button {
            if !account.isActive {
                pick(.account(account.id))
            }
        } label: {
            HStack(spacing: .space12) {
                AccountIdentity(account: account, avatarSize: Metrics.avatarSize)
                Spacer(minLength: .zero)
                ActiveAccountCheck(isShown: account.isActive)
            }
            .padding(.horizontal, .space16)
            .frame(minHeight: Metrics.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            if !account.isActive {
                Button(L10n.Settings.accountSignOut, role: .destructive) { pick(.remove(account)) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(account.isActive
            ? L10n.Settings.accountActiveLabel(account.displayName, account.serverHost)
            : L10n.Common.pair(account.displayName, account.serverHost))
            .accessibilityAddTraits(account.isActive ? [.isButton, .isSelected] : .isButton)
            .accessibilityValue(account.adminBadgeValue)
            .accessibilityActions {
                if !account.isActive {
                    Button(L10n.Settings.accountSignOut) { pick(.remove(account)) }
                }
            }
    }
}

private struct CardActionRow: View {
    let icon: Image
    let title: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: .space12) {
                icon
                    .iconFrame(.iconSmall)
                    .frame(width: Metrics.avatarSize)
                    .accessibilityHidden(true)
                Text(title)
                    .type(.body2(.semibold))
                    .lineLimit(1)
                Spacer(minLength: .zero)
            }
            .foregroundStyle(tint)
            .padding(.horizontal, .space16)
            .frame(minHeight: Metrics.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview("Switch account card") {
    let serverURL = URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/")
    SwitchAccountCard(
        accounts: [
            AccountSummary(id: "active", username: "Jane Doe", serverURL: serverURL, isActive: true, isAdmin: true),
            AccountSummary(id: "other", username: "Sam Rivers", serverURL: serverURL, isActive: false),
        ],
        activeName: "Jane Doe",
        isSigningOut: false,
        onClose: {},
        pick: { _ in },
        onAddAccount: {}
    )
}
