#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Constants {
        static let hostMinimumScale: CGFloat = 0.7
        static let rowHeight: CGFloat = .size56
    }

    struct LoginPhoneHeader: View {
        let store: StoreOf<LoginFormFeature>
        let onClose: (() -> Void)?
        let page: LoginFormFeature.Page
        let logoPage: LoginFormFeature.Page
        let content: LoginPageContent

        var body: some View {
            VStack(alignment: .leading, spacing: .space24) {
                ZStack {
                    logo
                    controls
                        .opacity(content == .shown || (page != .server && logoPage != .server) ? 1 : 0)
                }
                .frame(height: Constants.rowHeight)
                LoginBandTitle(title: title, message: message)
                    .opacity(content == .shown ? 1 : 0)
            }
            .animation(DSMotion.appear, value: store.codeMode)
            .accessibilityElement(children: .contain)
        }

        private var logo: some View {
            let isOnServerPage = logoPage == .server
            return LoginServerLogo(
                branding: isOnServerPage ? nil : store.branding,
                serverURL: isOnServerPage
                    ? nil
                    : LoginFormFeature.normalizedURL(scheme: store.scheme, host: store.host),
                size: isOnServerPage ? .size56 : .size40,
                radius: .radiusControl,
                monogramType: .body1(.semibold)
            )
            .frame(maxWidth: .infinity, alignment: isOnServerPage ? .leading : .trailing)
            .opacity(isOnServerPage && onClose != nil ? 0 : 1)
        }

        @ViewBuilder
        private var controls: some View {
            if page == .server {
                if onClose != nil {
                    HStack(spacing: .space12) {
                        closeButton
                        Text(L10n.Settings.addAccount)
                            .type(.body1(.semibold), style: .custom(.onAccent))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                serverRow
            }
        }

        private var title: String {
            switch page {
            case .server: onClose == nil ? L10n.Login.serverQuestion : L10n.Login.otherServerQuestion
            case .credentials: isAddingToKnownServer ? L10n.Settings.addAccount : L10n.Login.welcomeBack
            case .secondFactor: L10n.Login.codeTitle
            }
        }

        private var isAddingToKnownServer: Bool {
            onClose != nil && store.browserSession == .ephemeral
        }

        private var message: String? {
            switch page {
            case .server: L10n.Login.serverSubtitle
            case .credentials: nil
            case .secondFactor: store.codeMode.intro
            }
        }

        private var serverRow: some View {
            HStack(spacing: .space12) {
                if !isAddingToKnownServer {
                    backButton
                }
                closeButton
                VStack(alignment: .leading, spacing: .space2) {
                    Text(store.branding?.appName ?? store.host)
                        .type(.body1(.semibold), style: .custom(.onAccent))
                    if store.branding != nil {
                        Text(store.host)
                            .type(.body3(.regular), style: .custom(.onAccent))
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(Constants.hostMinimumScale)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            .padding(.trailing, .size40 + .space12)
        }

        @ViewBuilder
        private var closeButton: some View {
            if let onClose {
                bandButton(IconKit.close, label: L10n.Common.close, action: onClose)
            }
        }

        private var backButton: some View {
            bandButton(IconKit.back, label: L10n.Common.back) {
                switch store.currentPage {
                case .server: break
                case .credentials: store.send(.backButtonTapped)
                case .secondFactor: store.send(.secondFactorBackButtonTapped)
                }
            }
            .accessibilityIdentifier(AccessibilityIdentifiers.Login.backButton)
            .keyboardShortcut(.cancelAction)
        }

        private func bandButton(_ icon: Image, label: String, action: @escaping () -> Void) -> some View {
            Button(action: action) {
                icon
                    .resizable()
                    .scaledToFit()
                    .bold()
                    .frame(width: .iconXSmall, height: .iconXSmall)
                    .foregroundStyle(Color.primaryDS)
                    .frame(width: .size36, height: .size36)
                    .background(Color.regularCard, in: Circle())
                    .frame(width: .size44, height: .size44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(label)
        }
    }

    #Preview("Server") {
        LoginPhoneHeader(
            store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() },
            onClose: nil,
            page: .server,
            logoPage: .server,
            content: .shown
        )
        .background(LinearGradient.accent)
    }

    #Preview("Code, Add Account") {
        LoginPhoneHeader(
            store: Store(initialState: LoginFormFeature.State(currentPage: .secondFactor, host: SampleServer.host)) {
                LoginFormFeature()
            },
            onClose: {},
            page: .secondFactor,
            logoPage: .secondFactor,
            content: .shown
        )
        .background(LinearGradient.accent)
    }
#endif
