#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Constants {
        static let avatarSize: CGFloat = .size96
        static let avatarBaseSize: CGFloat = .size48
        static let badgeSize: CGFloat = .size32
        static let badgeIconSize: CGFloat = .iconXSmall
        static let ringInset: CGFloat = -.space4
        static let chipIconSize: CGFloat = .size12
        static let stripAvatarSize: CGFloat = .size44
    }

    struct LockPhoneView<Actions: View>: View {
        let store: StoreOf<LockFeature>
        @ViewBuilder let actions: () -> Actions
        @State private var addAccountCard = AddAccountCardPhase.hidden

        var body: some View {
            ScrollView {
                VStack(spacing: .space16) {
                    identity
                    Text(L10n.Lock.subtitle)
                        .type(.body1(.regular), style: .secondary)
                        .multilineTextAlignment(.center)
                        .padding(.bottom, .space8)
                    if let problem = store.problem {
                        DSNote(problem.message(account: store.account), kind: .error)
                            .accessibilityIdentifier(AccessibilityIdentifiers.Lock.problem)
                    }
                    actions()
                }
                .padding(.horizontal, .space24)
                .padding(.vertical, .space32)
                .frame(maxWidth: .sheetCardMaxWidth)
                .frame(maxWidth: .infinity)
                .containerRelativeFrame(.vertical, alignment: .center)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .top, spacing: .zero) { strip }
            .background(Color.regularCard.ignoresSafeArea())
            .environment(\.regularInsetFill, .regularSegment)
        }

        private var identity: some View {
            VStack(spacing: .space12) {
                AvatarView.person(store.account.displayName, size: Constants.avatarBaseSize)
                    .scaleEffect(Constants.avatarSize / Constants.avatarBaseSize)
                    .frame(width: Constants.avatarSize, height: Constants.avatarSize)
                    .overlay(alignment: .bottomTrailing) {
                        LockBadge(size: Constants.badgeSize, iconSize: Constants.badgeIconSize)
                    }
                    .padding(.bottom, .space4)
                    .accessibilityHidden(true)
                Text(store.account.displayName)
                    .type(.headline2, style: .primaryOnSurface)
                    .lineLimit(1)
                    .accessibilityLabel(L10n.Lock.title)
                    .accessibilityValue(store.account.displayName)
                    .accessibilityAddTraits(.isHeader)
                hostChip
            }
        }

        private var hostChip: some View {
            HStack(spacing: .space4) {
                IconKit.lock
                    .resizable()
                    .scaledToFit()
                    .frame(width: Constants.chipIconSize, height: Constants.chipIconSize)
                    .foregroundStyle(Color.secondaryText)
                    .accessibilityHidden(true)
                Text(store.account.serverHost)
                    .type(.body3(.semibold), style: .primaryOnSurface)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .padding(.horizontal, .space12)
            .frame(minHeight: .size32)
            .background(Capsule().fill(Color.regularRow))
        }

        @ViewBuilder
        private var strip: some View {
            let accounts = store.switchableAccounts
            if !accounts.isEmpty {
                VStack(spacing: .zero) {
                    ScrollView(.horizontal) {
                        HStack(spacing: .space16) {
                            ForEach(accounts) { account in
                                LockStripAccount(account: account, isCurrent: account.id == store.account.id) {
                                    store.send(.accountTapped(account.id))
                                }
                            }
                            LockStripAddAccount { addAccountCard = .shown }
                        }
                        .padding(.horizontal, .space16)
                        .padding(.vertical, .space12)
                    }
                    .scrollIndicators(.hidden)
                    .defaultScrollAnchor(.center)
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                    Divider()
                }
                .background(Color.regularCard)
                .disabled(store.isBusy)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(L10n.Settings.sectionAccounts)
                .addAccountCard($addAccountCard, servers: accounts.servers) {
                    store.send(.addAccountTapped(on: $0))
                }
            }
        }
    }

    private struct LockStripAddAccount: View {
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                VStack(spacing: .space4) {
                    IconKit.plus
                        .iconFrame(.iconSmall)
                        .foregroundStyle(Color.secondaryDS)
                        .frame(width: Constants.stripAvatarSize, height: Constants.stripAvatarSize)
                        .background(Circle().strokeBorder(Color.secondaryDS, style: .addAccountRing))
                    Text(L10n.Settings.addAccount)
                        .type(.caption(.regular), style: .secondary)
                        .lineLimit(1)
                        .frame(maxWidth: .size72)
                }
                .padding(.top, .space4)
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
        }
    }

    private struct LockStripAccount: View {
        let account: AccountSummary
        let isCurrent: Bool
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                VStack(spacing: .space4) {
                    LockAccountAvatar(account: account)
                        .overlay {
                            if isCurrent {
                                Circle()
                                    .strokeBorder(Color.accent, lineWidth: .borderWidthFocused)
                                    .padding(Constants.ringInset)
                            }
                        }
                    Text(account.displayName)
                        .type(
                            .caption(isCurrent ? .semibold : .regular),
                            style: isCurrent
                                ? .primaryOnSurface
                                : .secondary
                        )
                        .lineLimit(1)
                        .frame(maxWidth: .size72)
                }
                .padding(.top, .space4)
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .lockAccountAccessibility(account, isCurrent: isCurrent)
        }
    }

    #Preview("Password account") {
        LockView(store: Store(initialState: .preview(authMode: .local)) { LockFeature() })
    }

    #Preview("Several accounts, dark") {
        LockView(store: Store(initialState: .previewSeveralAccounts()) { LockFeature() })
            .environment(\.colorScheme, .dark)
    }
#endif
