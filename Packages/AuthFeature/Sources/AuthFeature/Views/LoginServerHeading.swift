import ClientCertificateFeature
import CoreModels
import DesignSystem
import Localization
import NetworkClient
import SwiftUI

private enum Constants {
    static let logoSize: CGFloat = .size56
    static let changeHeight: CGFloat = .size32
    #if os(macOS)
        static var nameType: Typography.TextType {
            .headline2
        }

        static let changeHitPadding: CGFloat = .zero
    #else
        static var nameType: Typography.TextType {
            .headline3
        }

        static let changeHitPadding: CGFloat = .space8
    #endif
}

struct LoginServerHeading: View {
    let branding: Branding?
    let host: String
    let serverURL: URL?
    var certificate: ClientCertificateSummary?
    let onChange: () -> Void

    var body: some View {
        VStack(spacing: .space4) {
            LoginServerLogo(branding: branding, serverURL: serverURL, size: Constants.logoSize)
                .padding(.bottom, .space8)
            VStack(spacing: .space4) {
                Text(branding?.appName ?? host)
                    .type(Constants.nameType)
                    .lineLimit(2)
                if branding != nil {
                    Text(host)
                        .type(.body2(.regular), style: .secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                if let certificate {
                    Label {
                        Text(certificate.subject)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    } icon: {
                        IconKit.accessRules
                            .foregroundStyle(Color.accentText)
                    }
                    .type(.body3(.regular), style: .secondary)
                    .padding(.top, .space4)
                }
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, .space32)
        .padding(.bottom, .space24)
        .padding(.horizontal, .space48)
        .background(
            RoundedRectangle(cornerRadius: .radiusLarge, style: .continuous)
                .fill(Color.macRow)
        )
        .overlay(alignment: .topTrailing) { changeButton }
    }

    private var changeButton: some View {
        Button(action: onChange) {
            Text(L10n.Common.change)
                .type(.body3(.semibold))
                .foregroundStyle(Color.primaryDS)
                .padding(.horizontal, .space12)
                .frame(minHeight: Constants.changeHeight)
                .background(Capsule().fill(Color.macCard))
                .padding(Constants.changeHitPadding)
                .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        .padding(.space12 - Constants.changeHitPadding)
        .accessibilityLabel(L10n.Common.change)
        .accessibilityValue(host)
        .accessibilityIdentifier(AccessibilityIdentifiers.Login.backButton)
        .keyboardShortcut(.cancelAction)
    }
}

#Preview("Branded") {
    LoginServerHeading(
        branding: Branding(appName: "Family Cloud"),
        host: "files.example.com",
        serverURL: nil,
        onChange: {}
    )
    .padding(.space24)
    .background(Color.macCard)
}

#Preview("Default server") {
    LoginServerHeading(branding: nil, host: "files.example.com", serverURL: nil, onChange: {})
        .padding(.space24)
        .background(Color.macCard)
}
