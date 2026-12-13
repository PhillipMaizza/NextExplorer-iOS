import CoreModels
import DesignSystem
import Localization
import SampleData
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
    let isAddingAccount: Bool
    let onClose: () -> Void
    let pick: (AccountCardPhase.Pick) -> Void
    let onAddAccount: () -> Void
    let onBack: () -> Void

    var body: some View {
        DSDynamicHeightSheet {
            ZStack(alignment: .top) {
                if isAddingAccount {
                    addPage
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    switchPage
                        .transition(.move(edge: .leading).combined(with: .opacity))
                }
            }
            .padding(.space24)
            .clipShape(Rectangle())
            .animation(DSMotion.pageTransition, value: isAddingAccount)
            .disabled(isSigningOut)
        }
    }

    private var switchPage: some View {
        VStack(spacing: .space16) {
            DSSheetHeader(
                icon: IconKit.account,
                title: L10n.MacSettings.switchAccountHeader,
                tint: .primaryDS,
                closeAccessibilityLabel: L10n.Common.close,
                onClose: onClose
            )
            VStack(spacing: .zero) {
                ForEach(accounts) { account in
                    row(account)
                    Divider()
                }
                CardActionRow(
                    title: L10n.Settings.addAccount,
                    tint: .primaryDS,
                    weight: .regular,
                    showsChevron: true,
                    action: onAddAccount
                ) {
                    AddAccountRing(size: Metrics.avatarSize)
                }
            }
            .dsCard(padding: .zero)
            CardActionRow(
                title: L10n.Settings.signOutOfAccount(activeName),
                tint: .negativeText,
                action: { pick(.signOut) }
            ) {
                IconKit.signOut
                    .iconFrame(.iconSmall)
                    .accessibilityHidden(true)
            }
            .dsCard(padding: .zero)
        }
    }

    private var addPage: some View {
        VStack(spacing: .space16) {
            DSSheetHeader(
                icon: IconKit.plus,
                title: L10n.Settings.addAccount,
                closeAccessibilityLabel: L10n.Common.close,
                back: DSSheetHeader.Back(accessibilityLabel: L10n.Common.back, action: onBack),
                onClose: onClose
            )
            AddAccountChoiceCard(servers: accounts.servers) { pick(.server($0)) }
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
            .padding(.vertical, .space12)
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
        .accessibilityLabel(
            account.isActive
                ? L10n.Settings.accountActiveLabel(account.displayName, account.serverHost)
                : L10n.Common.pair(account.displayName, account.serverHost)
        )
        .accessibilityAddTraits(account.isActive ? [.isButton, .isSelected] : .isButton)
        .accessibilityValue(account.adminBadgeValue)
        .accessibilityActions {
            if !account.isActive {
                Button(L10n.Settings.accountSignOut) { pick(.remove(account)) }
            }
        }
    }
}

private struct CardActionRow<Leading: View>: View {
    let title: String
    let tint: Color
    var weight = Typography.Trait.semibold
    var showsChevron = false
    let action: () -> Void
    @ViewBuilder let leading: () -> Leading

    var body: some View {
        Button(action: action) {
            HStack(spacing: .space12) {
                leading()
                    .frame(width: Metrics.avatarSize)
                Text(title)
                    .type(.body2(weight))
                    .lineLimit(1)
                Spacer(minLength: .zero)
                if showsChevron {
                    IconKit.chevronRight
                        .iconFrame(.iconXSmall)
                        .foregroundStyle(Color.secondaryDS)
                        .accessibilityHidden(true)
                }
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
    let serverURL = SampleServer.url
    SwitchAccountCard(
        accounts: [
            AccountSummary(
                id: "active",
                username: SampleName.janeDoe,
                serverURL: serverURL,
                isActive: true,
                isAdmin: true
            ),
            AccountSummary(id: "other", username: "Sam Rivers", serverURL: serverURL, isActive: false),
        ],
        activeName: SampleName.janeDoe,
        isSigningOut: false,
        isAddingAccount: false,
        onClose: {},
        pick: { _ in },
        onAddAccount: {},
        onBack: {}
    )
}
