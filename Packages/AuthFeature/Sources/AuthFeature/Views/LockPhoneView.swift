#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Constants {
        static let avatarSize: CGFloat = .size72
        static let rowAvatarSize: CGFloat = .size36
        static let stackAvatarSize: CGFloat = .size32
        static let stackOverlap: CGFloat = -.space8
        static let stackedAccounts = 2
        static let rowMinHeight: CGFloat = .size56
    }

    struct LockPhoneView<Unlock: View, SignOut: View>: View {
        @Bindable var store: StoreOf<LockFeature>
        @ViewBuilder let unlock: () -> Unlock
        @ViewBuilder let signOut: () -> SignOut

        var body: some View {
            LoginBandPage(surface: .backgroundPrimary) {
                header
            } content: {
                ScrollView {
                    VStack(spacing: .space16) {
                        identity
                        if let problem = store.problem {
                            DSNote(problem.message(account: store.account), kind: .error)
                                .accessibilityIdentifier(AccessibilityIdentifiers.Lock.problem)
                        }
                        unlock()
                        signOut()
                    }
                    .padding(.space24)
                    .containerRelativeFrame(.vertical, alignment: .center)
                }
                .scrollBounceBehavior(.basedOnSize)
                .safeAreaInset(edge: .bottom, spacing: .zero) {
                    accountsCard
                        .padding(.horizontal, .space24)
                        .padding(.vertical, .space16)
                        .disabled(store.isBusy)
                }
            }
            .environment(\.regularInsetFill, .regularSegment)
            .addAccountCard(
                $store.addAccountCard,
                servers: store.listedAccounts.servers,
                back: store.accountList == .leftForAdd ? { store.send(.accountListButtonTapped) } : nil,
                add: { store.send(.addAccountButtonTapped(on: $0)) }
            )
            .dsSheet(
                isPresented: $store.isAccountListOpen,
                onDismiss: { store.send(.accountListDismissed) }
            ) {
                LockAccountsSheet(store: store)
            }
        }

        private var header: some View {
            VStack(alignment: .leading, spacing: .space24) {
                IconKit.lock
                    .iconFrame(.iconLarge)
                    .foregroundStyle(Color.onAccent)
                    .accessibilityHidden(true)
                LoginBandTitle(title: L10n.Lock.title, message: L10n.Lock.subtitle)
            }
        }

        private var identity: some View {
            VStack(spacing: .space16) {
                AvatarView.person(store.account.displayName, size: Constants.avatarSize)
                    .accessibilityHidden(true)
                    .overlay(alignment: .bottomTrailing) {
                        LoginServerLogo(branding: nil, logoImageData: nil, size: .size32, radius: .radiusControl)
                            .offset(x: .space12, y: .space8)
                            .accessibilityHidden(true)
                    }
                VStack(spacing: .space2) {
                    Text(store.account.displayName)
                        .type(.headline3)
                    Text(store.account.serverHost)
                        .type(.body2(.regular), style: .secondary)
                }
                .lineLimit(1)
                .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
        }

        private var accountsCard: some View {
            let others = store.otherSwitchableAccounts
            return LockPhoneCard(fill: .backgroundSecondary) {
                if others.count > 1 {
                    LockPhoneStackRow(accounts: Array(others.prefix(Constants.stackedAccounts))) {
                        store.send(.accountListButtonTapped)
                    }
                } else {
                    if let other = others.first {
                        LockPhoneRow(name: other.displayName, detail: other.serverHost) {
                            AvatarView.person(other.displayName, size: Constants.rowAvatarSize)
                        } trailing: {
                            Button(L10n.Settings.switchAccountButton) {
                                store.send(.accountButtonTapped(other.id))
                            }
                            .buttonStyle(.ds(.tertiary, width: .full))
                            .fixedSize()
                            .padding(.trailing, -.space16)
                        }
                        Divider()
                    }
                    LockPhoneAddAccountRow {
                        store.send(.addAccountRowButtonTapped)
                    }
                }
            }
        }
    }

    private struct LockAccountsSheet: View {
        let store: StoreOf<LockFeature>

        var body: some View {
            DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction, dragIndicator: .hidden) {
                VStack(alignment: .leading, spacing: .space16) {
                    DSSheetHeader(
                        icon: IconKit.person,
                        title: L10n.Settings.sectionAccounts,
                        tone: .neutral,
                        closeAccessibilityLabel: L10n.Common.close
                    ) {
                        store.send(.accountListDismissed)
                    }
                    LockPhoneCard {
                        ForEach(store.listedAccounts) { account in
                            row(account)
                            Divider()
                        }
                        LockPhoneAddAccountRow { store.send(.accountListAddButtonTapped) }
                    }
                }
                .padding(.space24)
            }
        }

        private func row(_ account: AccountSummary) -> some View {
            let isCurrent = account.id == store.account.id
            return Button {
                store.send(.accountButtonTapped(account.id))
            } label: {
                LockPhoneRow(name: account.displayName, detail: account.serverHost) {
                    AvatarView.person(account.displayName, size: Constants.rowAvatarSize)
                } trailing: {
                    IconKit.checkmark
                        .bold()
                        .foregroundStyle(Color.accentText)
                        .opacity(isCurrent ? 1 : 0)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .lockAccountAccessibility(account, isCurrent: isCurrent)
        }
    }

    private struct LockPhoneCard<Rows: View>: View {
        var fill = Color.regularRow
        @ViewBuilder let rows: () -> Rows

        var body: some View {
            VStack(spacing: .zero, content: rows)
                .regularOutlinedRows(radius: .radiusMedium, fill: fill)
        }
    }

    private struct LockPhoneRow<Leading: View, Trailing: View>: View {
        let name: String
        let detail: String?
        @ViewBuilder let leading: () -> Leading
        @ViewBuilder let trailing: () -> Trailing

        var body: some View {
            HStack(spacing: .space12) {
                leading()
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(name)
                        .type(.body2(.semibold))
                    if let detail {
                        Text(detail)
                            .type(.body3(.regular), style: .secondary)
                    }
                }
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                trailing()
            }
            .padding(.horizontal, .space16)
            .padding(.vertical, .space12)
            .frame(minHeight: Constants.rowMinHeight)
        }
    }

    private extension LockPhoneRow where Trailing == EmptyView {
        init(name: String, detail: String?, @ViewBuilder leading: @escaping () -> Leading) {
            self.init(name: name, detail: detail, leading: leading) { EmptyView() }
        }
    }

    private struct LockPhoneAddAccountRow: View {
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                LockPhoneRow(name: L10n.Settings.addAccount, detail: nil) {
                    IconKit.plus
                        .iconFrame(.iconSmall)
                        .foregroundStyle(Color.accentText)
                        .frame(width: Constants.rowAvatarSize, height: Constants.rowAvatarSize)
                        .background(Circle().fill(Color.accent.opacity(.opacityWash)))
                } trailing: {
                    DSChevron()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
        }
    }

    private struct LockPhoneStackRow: View {
        let accounts: [AccountSummary]
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                LockPhoneRow(name: L10n.Lock.selectOrAddAccount, detail: nil) {
                    HStack(spacing: Constants.stackOverlap) {
                        ForEach(Array(accounts.enumerated()), id: \.element.id) { index, account in
                            AvatarView.person(account.displayName, size: Constants.stackAvatarSize)
                                .padding(.space2)
                                .background(Circle().fill(Color.backgroundPrimary))
                                .zIndex(Double(-index))
                        }
                    }
                } trailing: {
                    DSChevron()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
        }
    }

    #Preview("One account") {
        LockView(store: Store(initialState: .preview(authMode: .local)) { LockFeature() })
    }

    #Preview("Two accounts, dark") {
        LockView(store: Store(initialState: .previewSeveralAccounts()) { LockFeature() })
            .environment(\.colorScheme, .dark)
    }
#endif
