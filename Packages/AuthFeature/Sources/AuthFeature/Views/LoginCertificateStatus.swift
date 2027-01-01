import ClientCertificateFeature
import CoreModels
import DesignSystem
import Localization
import NetworkClient
import NXTFoundation
import SwiftUI

/// "Using client certificate X · Change" on the login pages, so someone who picked the wrong
/// file can swap it before the server refuses it. Includes the expiry warning when it applies.
struct LoginCertificateStatus: View {
    let summary: ClientCertificateSummary
    let onChange: () -> Void

    var body: some View {
        #if os(macOS)
            VStack(alignment: .leading, spacing: .space8) {
                HStack(spacing: .space12) {
                    IconKit.certificate
                        .foregroundStyle(Color.accentText)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: .space2) {
                        Text(L10n.Login.clientCertificateAdded)
                            .type(.body3(.semibold))
                        Text(summary.subject)
                            .type(.caption(.regular), style: .secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    Button(L10n.Login.changeClientCertificate, action: onChange)
                        .buttonStyle(.ds(.secondary, size: .small))
                }
                .padding(.space12)
                .background(
                    RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                        .fill(Color.regularRow)
                )
                ClientCertificateExpiryWarning(summary: summary)
            }
        #else
            iosBody
        #endif
    }

    #if os(iOS)
        private var iosBody: some View {
            VStack(alignment: .leading, spacing: .space8) {
                DSNote(
                    L10n.Login.usingClientCertificate(summary.subject),
                    kind: .info,
                    actionTitle: L10n.Login.changeClientCertificate,
                    actionStyle: .link,
                    action: onChange
                )
                ClientCertificateExpiryWarning(summary: summary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    #endif
}

#Preview("In use") {
    LoginCertificateStatus(summary: .init(subject: SampleName.exampleIPhone), onChange: {})
        .padding(.space24)
}

#Preview("Expiring soon") {
    LoginCertificateStatus(
        summary: .init(subject: SampleName.exampleIPhone, expiresAt: Date().addingTimeInterval(4 * TimeInterval.day)),
        onChange: {}
    )
    .padding(.space24)
}
