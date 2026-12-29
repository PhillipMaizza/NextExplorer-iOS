#if os(iOS)
    import CoreModels
    import DesignSystem
    import Localization
    import NXTFoundation
    import SwiftUI

    private enum Constants {
        static let tileSize: CGFloat = .size44
        static let tileIconSize: CGFloat = .size20
    }

    struct LockRail: View {
        let accounts: [AccountSummary]
        let currentAccountID: String
        let isBusy: Bool
        let onAccountTapped: (String) -> Void
        let onAddAccountTapped: (URL?) -> Void

        var body: some View {
            TouchRail {
                IconKit.lock
                    .resizable()
                    .scaledToFit()
                    .frame(width: Constants.tileIconSize, height: Constants.tileIconSize)
                    .foregroundStyle(Color.accentText)
                    .frame(width: Constants.tileSize, height: Constants.tileSize)
                    .background(
                        RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                            .fill(Color.regularSelection)
                            .elevation(.level1)
                    )
                    .accessibilityElement()
                    .accessibilityLabel(L10n.Lock.status)
                    .padding(.top, .space16)
                Spacer(minLength: .space24)
                accountTiles
            }
        }

        private var accountTiles: some View {
            VStack(spacing: .space8) {
                ForEach(accounts) { account in
                    LockRailAccount(account: account, isCurrent: account.id == currentAccountID) {
                        onAccountTapped(account.id)
                    }
                }
                AddAccountChooser(servers: accounts.servers, arrowEdge: .leading, add: onAddAccountTapped) {
                    IconKit.plus
                        .iconFrame(.size16)
                        .foregroundStyle(Color.secondaryDS)
                        .frame(width: Constants.tileSize, height: Constants.tileSize)
                        .background(Circle().strokeBorder(Color.secondaryDS, style: .addAccountRing))
                        .contentShape(Circle())
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabel(L10n.Settings.addAccount)
            }
            .padding(.horizontal, .space8)
            .disabled(isBusy)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(L10n.Settings.sectionAccounts)
        }
    }

    private struct LockRailAccount: View {
        let account: AccountSummary
        let isCurrent: Bool
        let action: () -> Void
        @State private var isHovered = false

        var body: some View {
            Button(action: action) {
                VStack(spacing: .space8) {
                    LockAccountAvatar(account: account, ring: .regularChrome)
                    Text(account.displayName.firstWord)
                        .type(.caption(isCurrent ? .semibold : .regular))
                        .foregroundStyle(Color.regularChromeText)
                        .lineLimit(1)
                }
                .padding(.vertical, .space8)
                .padding(.horizontal, .space4)
                .frame(maxWidth: .infinity)
                .background {
                    if isCurrent {
                        RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
                            .fill(Color.regularSelection)
                            .elevation(.level1, isHovered: isHovered)
                    }
                }
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
            }
            .buttonStyle(DSPressableButtonStyle())
            .lockAccountAccessibility(account, isCurrent: isCurrent)
        }
    }

    #Preview("Rail, several accounts") {
        LockRail(
            accounts: LockFeature.State.previewSeveralAccounts().listedAccounts,
            currentAccountID: LockFeature.State.preview(authMode: .local).account.id,
            isBusy: false,
            onAccountTapped: { _ in },
            onAddAccountTapped: { _ in }
        )
        .frame(height: 900)
        .background(Color.regularChrome)
    }
#endif
