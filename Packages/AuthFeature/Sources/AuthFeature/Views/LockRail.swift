#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Constants {
        static let width: CGFloat = .size96
        static let logoSize: CGFloat = .size40
        static let tileSize: CGFloat = .size44
        static let tileIconSize: CGFloat = .size20
        static let topPadding: CGFloat = .space48
    }

    struct LockRail: View {
        let store: StoreOf<LockFeature>

        var body: some View {
            VStack(spacing: .space16) {
                IconKit.logo
                    .resizable()
                    .frame(width: Constants.logoSize, height: Constants.logoSize)
                    .accessibilityHidden(true)
                IconKit.lock
                    .resizable()
                    .scaledToFit()
                    .frame(width: Constants.tileIconSize, height: Constants.tileIconSize)
                    .foregroundStyle(Color.accentText)
                    .frame(width: Constants.tileSize, height: Constants.tileSize)
                    .background(
                        RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                            .fill(Color.macSelection)
                            .elevation(.level1)
                    )
                    .accessibilityElement()
                    .accessibilityLabel(L10n.Lock.status)
                Spacer(minLength: .space24)
                accounts
            }
            .padding(.top, Constants.topPadding)
            .padding(.bottom, .space24)
            .frame(width: Constants.width)
            .frame(maxHeight: .infinity)
        }

        private var accounts: some View {
            let accounts = store.listedAccounts
            return VStack(spacing: .space8) {
                ForEach(accounts) { account in
                    LockRailAccount(account: account, isCurrent: account.id == store.account.id) {
                        store.send(.accountTapped(account.id))
                    }
                }
                AddAccountChooser(servers: accounts.servers, arrowEdge: .leading) {
                    store.send(.addAccountTapped(on: $0))
                } label: {
                    IconKit.plus
                        .iconFrame(.iconSmall)
                        .foregroundStyle(Color.secondaryDS)
                        .frame(width: Constants.tileSize, height: Constants.tileSize)
                        .background(Circle().strokeBorder(Color.secondaryDS, style: .addAccountRing))
                        .contentShape(Circle())
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabel(L10n.Settings.addAccount)
            }
            .disabled(store.isBusy)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(L10n.Settings.sectionAccounts)
        }
    }

    private struct LockRailAccount: View {
        let account: AccountSummary
        let isCurrent: Bool
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                LockAccountAvatar(account: account, ring: .macChrome)
                    .padding(.space4)
                    .background {
                        if isCurrent {
                            RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
                                .fill(Color.macSelection)
                                .elevation(.level1)
                        }
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .lockAccountAccessibility(account, isCurrent: isCurrent)
        }
    }

    #Preview("Rail, several accounts") {
        LockRail(store: Store(initialState: .previewSeveralAccounts()) { LockFeature() })
            .frame(height: 900)
            .background(Color.macChrome)
    }
#endif
