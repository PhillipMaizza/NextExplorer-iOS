#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct LoginPhoneTopBar: View {
        let store: StoreOf<LoginFormFeature>
        let onClose: (() -> Void)?

        var body: some View {
            let step = LoginStep(page: store.currentPage)
            let count = LoginStep.visible(on: store.currentPage).count
            HStack(spacing: .space12) {
                if store.currentPage != .server {
                    backButton
                        .transition(.opacity)
                }
                if let onClose {
                    DSCloseButton(action: onClose, accessibilityLabel: L10n.Common.close)
                    Spacer(minLength: .zero)
                } else {
                    RegularProgressBar(
                        value: Double(step.rawValue) / Double(count),
                        track: Color.primaryDS.opacity(.opacityFaint)
                    )
                    .animation(DSMotion.pageTransition, value: step)
                    Text(L10n.Login.stepProgress(step.rawValue, count))
                        .type(.body3(.semibold), style: .secondary)
                        .monospacedDigit()
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: .size44)
            .overlay {
                if onClose != nil {
                    Text(L10n.Settings.addAccount)
                        .type(.body1(.semibold))
                        .accessibilityAddTraits(.isHeader)
                }
            }
            .padding(.horizontal, .space16)
            .padding(.vertical, .space8)
            .animation(DSMotion.pageTransition, value: store.currentPage)
            .accessibilityElement(children: .contain)
        }

        private var backButton: some View {
            Button {
                switch store.currentPage {
                case .server: break
                case .credentials: store.send(.backButtonTapped)
                case .secondFactor: store.send(.secondFactorBackButtonTapped)
                }
            } label: {
                IconKit.back
                    .resizable()
                    .scaledToFit()
                    .bold()
                    .frame(width: .iconXSmall, height: .iconXSmall)
                    .foregroundStyle(Color.primaryDS)
                    .frame(width: .size36, height: .size36)
                    .dsGlass(isInteractive: true, in: Circle())
                    .frame(width: .size44, height: .size44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(L10n.Common.back)
            .accessibilityIdentifier(AccessibilityIdentifiers.Login.backButton)
            .keyboardShortcut(.cancelAction)
        }
    }

    #Preview("Server") {
        LoginPhoneTopBar(store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() }, onClose: nil)
    }

    #Preview("Log In, Add Account") {
        LoginPhoneTopBar(
            store: Store(initialState: LoginFormFeature.State(currentPage: .credentials)) { LoginFormFeature() },
            onClose: {}
        )
    }
#endif
