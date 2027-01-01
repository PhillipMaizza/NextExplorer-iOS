import ClientCertificateFeature
import CoreModels
import DesignSystem
import Localization
import NetworkClient
import SampleData
import SwiftUI

private enum Constants {
    static let logoSize: CGFloat = .size56
    static let certificateTileSize: CGFloat = .size40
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
    var onReplaceCertificate: () -> Void = {}
    let onChange: () -> Void

    private var expiry: ClientCertificateSummary.Expiry {
        certificate?.expiry(now: Date()) ?? .valid
    }

    var body: some View {
        VStack(spacing: .zero) {
            server
            if let certificate, let notice = CertificateNotice(expiry) {
                noticeRow(certificate, notice)
            }
        }
        .background(Color.regularRow)
        .clipShape(RoundedRectangle(cornerRadius: .radiusLarge, style: .continuous))
        .overlay(alignment: .topTrailing) { changeButton }
    }

    private var server: some View {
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
                if let certificate, expiry == .valid {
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

#Preview("Expired certificate") {
    LoginServerHeading(
        branding: nil,
        host: SampleServer.filesHost,
        logoImageData: nil,
        certificate: .init(subject: SampleName.exampleIPhone, expiresAt: .distantPast),
        onChange: {}
    )
    .padding(.space24)
    .background(Color.regularCard)
}

#Preview("Certificate expires soon") {
    LoginServerHeading(
        branding: nil,
        host: SampleServer.filesHost,
        logoImageData: nil,
        certificate: .init(subject: SampleName.exampleIPhone, expiresAt: Date().addingTimeInterval(.day)),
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
    func noticeRow(_ certificate: ClientCertificateSummary, _ notice: CertificateNotice) -> some View {
        VStack(spacing: .zero) {
            Rectangle()
                .fill(Color.regularLine)
                .frame(height: .borderWidthHairline)
            HStack(spacing: .space12) {
                EmptyGuideTile(icon: notice.icon, size: Constants.certificateTileSize, tone: notice.tone)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(certificate.subject)
                        .type(.body2(.semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if let expiresAt = certificate.expiresAt {
                        Text(notice.text(expiresAt.formatted(date: .abbreviated, time: .omitted)))
                            .type(.body3(.regular))
                            .foregroundStyle(notice.textColor)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                Button(L10n.Browse.transferConflictReplace, action: onReplaceCertificate)
                    .buttonStyle(.ds(.secondary, size: .small))
                    .accessibilityLabel(L10n.ClientCertificate.replace)
            }
            .padding(.space16)
        }
    }

    func certificateLine(_ certificate: ClientCertificateSummary) -> some View {
        Label {
            Text(certificate.subject)
                .lineLimit(1)
                .truncationMode(.middle)
        } icon: {
            IconKit.lock
                .iconFrame(.size12)
                .foregroundStyle(Color.accent)
        }
        .type(.body3(.regular), style: .secondary)
        .padding(.top, .space4)
    }
}

private enum CertificateNotice {
    case expiringSoon, expired

    init?(_ expiry: ClientCertificateSummary.Expiry) {
        switch expiry {
        case .valid: return nil
        case .expiringSoon: self = .expiringSoon
        case .expired: self = .expired
        }
    }

    var icon: Image {
        switch self {
        case .expiringSoon: IconKit.warning
        case .expired: IconKit.error
        }
    }

    var tone: EmptyGuideTile.Tone {
        switch self {
        case .expiringSoon: .accent
        case .expired: .negative
        }
    }

    var textColor: Color {
        switch self {
        case .expiringSoon: .accentText
        case .expired: .negativeText
        }
    }

    func text(_ date: String) -> String {
        switch self {
        case .expiringSoon: L10n.ClientCertificate.expires(date)
        case .expired: L10n.ApiTokens.expired(date)
        }
    }
}
