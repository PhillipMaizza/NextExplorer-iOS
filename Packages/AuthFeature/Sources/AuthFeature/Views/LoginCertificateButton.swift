import CoreModels
import DesignSystem
import Localization
import SwiftUI

/// Offered on the server page after the server refused the handshake over its client
/// certificate: opens the certificate sheet for that exact server.
struct LoginCertificateButton: View {
    let kind: LoginFormFeature.CertificatePrompt.Kind
    let action: () -> Void

    var body: some View {
        DSLinkRow(
            kind.title,
            subtitle: L10n.Login.addClientCertificateHint,
            icon: IconKit.certificate,
            style: .outlined,
            action: action
        )
        .accessibilityIdentifier(AccessibilityIdentifiers.Login.clientCertificateButton)
    }
}

#Preview("Required") {
    LoginCertificateButton(kind: .missing, action: {})
        .padding(.space24)
}

#Preview("Rejected") {
    LoginCertificateButton(kind: .rejected, action: {})
        .padding(.space24)
}
