#if os(iOS)
    import CoreModels
    import DesignSystem
    import Localization
    import SampleData
    import SwiftUI

    private enum Constants {
        static let hostMinimumScale: CGFloat = 0.7
        static let rowHeight: CGFloat = .size56
    }

    struct LoginPhoneHeader: View {
        let host: String
        let branding: Branding?
        let logoImageData: Data?
        let codeMode: LoginFormFeature.CodeMode
        let isEphemeralSession: Bool
        let onClose: (() -> Void)?
        let onBack: () -> Void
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
            .animation(DSMotion.appear, value: codeMode)
            .accessibilityElement(children: .contain)
        }

        private var logo: some View {
            let isOnServerPage = logoPage == .server
            return LoginServerLogo(
                branding: isOnServerPage ? nil : branding,
                logoImageData: isOnServerPage ? nil : logoImageData,
                size: isOnServerPage ? .size56 : .size40,
                radius: .radiusControl,
                monogramType: .body1(.semibold)
            )
            .frame(maxWidth: .infinity, alignment: isOnServerPage ? .leading : .trailing)
            .opacity(onClose == nil ? 1 : 0)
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
            case .credentials: isAddingToKnownServer ? L10n.Settings.addAccount : L10n.Login.submit
            case .secondFactor: codeMode.title
            }
        }

        private var isAddingToKnownServer: Bool {
            onClose != nil && isEphemeralSession
        }

        private var message: String? {
            switch page {
            case .server: L10n.Login.serverSubtitle
            case .credentials: nil
            case .secondFactor: codeMode.intro
            }
        }

        private var serverRow: some View {
            HStack(spacing: .space12) {
                leadingButton
                VStack(alignment: .leading, spacing: .space2) {
                    Text(branding?.appName ?? host)
                        .type(.body1(.semibold), style: .custom(.onAccent))
                    if branding != nil {
                        Text(host)
                            .type(.body3(.regular), style: .custom(.onAccent))
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(Constants.hostMinimumScale)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            .padding(.trailing, .size40 + .space12)
            .overlay(alignment: .trailing) {
                if !isAddingToKnownServer || page != .credentials {
                    closeButton
                }
            }
        }

        @ViewBuilder
        private var closeButton: some View {
            if let onClose {
                bandButton(IconKit.close, label: L10n.Common.close, action: onClose)
            }
        }

        private var leadingButton: some View {
            let closes = onClose != nil && isAddingToKnownServer && page == .credentials
            return bandButton(
                closes ? IconKit.close : IconKit.back,
                label: closes ? L10n.Common.close : L10n.Common.back,
                action: closes ? (onClose ?? onBack) : onBack
            )
            .accessibilityIdentifier(closes ? "" : AccessibilityIdentifiers.Login.backButton)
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
            host: "",
            branding: nil,
            logoImageData: nil,
            codeMode: .authenticator,
            isEphemeralSession: false,
            onClose: nil,
            onBack: {},
            page: .server,
            logoPage: .server,
            content: .shown
        )
        .background(LinearGradient.accent)
    }

    #Preview("Code, Add Account") {
        LoginPhoneHeader(
            host: SampleServer.host,
            branding: nil,
            logoImageData: nil,
            codeMode: .authenticator,
            isEphemeralSession: false,
            onClose: {},
            onBack: {},
            page: .secondFactor,
            logoPage: .secondFactor,
            content: .shown
        )
        .background(LinearGradient.accent)
    }
#endif
