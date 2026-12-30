import ClientCertificateFeature
import CoreModels
import DesignSystem
import Localization
import NetworkClient
import SampleData
import SwiftUI

private enum Constants {
    static let logoSize: CGFloat = .size56
    #if os(macOS)
        static var nameType: Typography.TextType {
            .headline2
        }
    #else
        static var nameType: Typography.TextType {
            .headline3
        }

    #endif
}

struct LoginServerHeading: View {
    let branding: Branding?
    let host: String
    let logoImageData: Data?
    var certificate: ClientCertificateSummary?
    let onChange: () -> Void

    var body: some View {
        VStack(spacing: .space4) {
            LoginServerLogo(branding: branding, logoImageData: logoImageData, size: Constants.logoSize)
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
                    certificateLine(certificate)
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
                .fill(Color.regularRow)
        )
        .overlay(alignment: .topTrailing) { changeButton }
    }

    private var changeButton: some View {
        Button(L10n.Common.change, action: onChange)
            .buttonStyle(.ds(.secondary, size: .small))
            .padding(.space12)
            .accessibilityValue(host)
            .accessibilityIdentifier(AccessibilityIdentifiers.Login.backButton)
            .keyboardShortcut(.cancelAction)
    }
}

#Preview("Branded") {
    LoginServerHeading(
        branding: Branding(appName: "Family Cloud"),
        host: SampleServer.filesHost,
        logoImageData: nil,
        onChange: {}
    )
    .padding(.space24)
    .background(Color.regularCard)
}

#Preview("Default server") {
    LoginServerHeading(branding: nil, host: SampleServer.filesHost, logoImageData: nil, onChange: {})
        .padding(.space24)
        .background(Color.regularCard)
}

private extension LoginServerHeading {
    func certificateLine(_ certificate: ClientCertificateSummary) -> some View {
        let isWarned = certificate.expiry(now: Date()) != .valid
        return VStack(spacing: .space4) {
            Label {
                Text(certificate.subject)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } icon: {
                (isWarned ? IconKit.warning : IconKit.lock)
                    .iconFrame(.size12)
                    .foregroundStyle(isWarned ? Color.accentText : Color.accent)
                    .swapInPlace(isWarned)
            }
            .type(.body3(.regular), style: .secondary)
            ClientCertificateExpiryWarning(summary: certificate)
                .multilineTextAlignment(.center)
        }
        .padding(.top, .space4)
    }
}
