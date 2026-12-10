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
        static let stackOverlap: CGFloat = -.space12
        static let stackedAccounts = 2
        static let rowMinHeight: CGFloat = .size56
        static let sheetMaxHeightFraction: CGFloat = 0.9
    }

    private enum AddAccountSource {
        case lockScreen
        case accountList
    }

    struct LockPhoneView<Unlock: View, SignOut: View>: View {
        let store: StoreOf<LockFeature>
        @ViewBuilder let unlock: () -> Unlock
        @ViewBuilder let signOut: () -> SignOut
        @State private var addAccountCard = AddAccountCardPhase.hidden
        @State private var addAccountSource = AddAccountSource.lockScreen

        var body: some View {
            LoginBandPage {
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
                $addAccountCard,
                servers: store.listedAccounts.servers,
                back: addAccountSource == .accountList ? { store.send(.accountListTapped) } : nil,
                add: { store.send(.addAccountTapped(on: $0)) }
            )
            .dsSheet(
                isPresented: Binding(
                    get: { store.accountList == .open },
                    set: {
                        if !$0, store.accountList == .open {
                            store.send(.accountListDismissed)
                        }
                    }
                ),
                onDismiss: {
                    if store.accountList == .closingToAdd {
                        store.send(.accountListDismissed)
                        addAccountSource = .accountList
                        addAccountCard = .shown
                    }
                }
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
                        LoginServerLogo(branding: nil, serverURL: nil, size: .size32, radius: .radiusControl)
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
            let others = store.switchableAccounts.filter { $0.id != store.account.id }
            return LockPhoneCard {
                if others.count > 1 {
                    LockPhoneStackRow(accounts: Array(others.prefix(Constants.stackedAccounts))) {
                        store.send(.accountListTapped)
                    }
                } else {
                    if let other = others.first {
                        LockPhoneRow(name: other.displayName, detail: other.serverHost) {
                            AvatarView.person(other.displayName, size: Constants.rowAvatarSize)
                        } trailing: {
                            DSButton(L10n.Settings.switchAccountButton, style: .outline, size: .small) {
                                store.send(.accountTapped(other.id))
                            }
                            .fixedSize()
                        }
                        Divider()
                    }
                    LockPhoneAddAccountRow {
                        addAccountSource = .lockScreen
                        addAccountCard = .shown
                    }
                }
            }
        }
    }

    private struct LockAccountsSheet: View {
        let store: StoreOf<LockFeature>

        var body: some View {
            DSDynamicHeightSheet(maxHeightFraction: Constants.sheetMaxHeightFraction, dragIndicator: .hidden) {
                VStack(alignment: .leading, spacing: .space16) {
                    DSSheetHeader(
                        icon: IconKit.person,
                        title: L10n.Settings.sectionAccounts,
                        tint: .primaryDS,
                        closeAccessibilityLabel: L10n.Common.close,
                        closeStyle: .glass
                    ) {
                        store.send(.accountListDismissed)
                    }
                    LockPhoneCard {
                        ForEach(store.listedAccounts) { account in
                            row(account)
                            Divider()
                        }
                        LockPhoneAddAccountRow { store.send(.accountListAddTapped) }
                    }
                }
                .padding(.space24)
            }
        }

        private func row(_ account: AccountSummary) -> some View {
            let isCurrent = account.id == store.account.id
            return Button {
                store.send(.accountTapped(account.id))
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
        @ViewBuilder let rows: () -> Rows

        var body: some View {
            VStack(spacing: .zero, content: rows)
                .background(RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous).fill(Color.regularRow))
                .overlay(
                    RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
                        .strokeBorder(Color.regularLine, lineWidth: .borderWidthHairline)
                )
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
                        ForEach(accounts) { account in
                            AvatarView.person(account.displayName, size: Constants.stackAvatarSize)
                                .padding(.space2)
                                .background(Circle().fill(Color.regularRow))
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
