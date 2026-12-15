import ClientCertificateFeature
import CoreModels
import DesignSystem
import Localization
import NXTFoundation
import SwiftUI

/// The Settings row for the client certificate presented to this account's server (mTLS),
/// with the installed certificate's name as its value. Opens the shared certificate sheet.
struct SettingsClientCertificateRow: View {
    let detail: String
    let isDisabled: Bool
    let onTap: () -> Void

    var body: some View {
        DSNavigationRow(
            title: L10n.Settings.clientCertificate,
            icon: IconKit.accessRules,
            accessory: .linkDetail(detail),
            action: onTap
        )
        .disabled(isDisabled)
    }
}

@MainActor
private func previewRow(_ status: ClientCertificateFeature.Status) -> some View {
    List {
        SettingsClientCertificateRow(detail: status.settingsDetail(now: Date()), isDisabled: false) {}
    }
}

#Preview("None") { previewRow(.empty) }

#Preview("Installed") { previewRow(.installed(.init(subject: SampleName.exampleIPhone))) }

#Preview("Loading") { previewRow(.loading) }

#Preview("Expiring soon") {
    previewRow(.installed(.init(
        subject: SampleName.exampleIPhone, expiresAt: Date().addingTimeInterval(3 * TimeInterval.day)
    )))
}

#Preview("Expired") {
    previewRow(.installed(.init(
        subject: SampleName.exampleIPhone, expiresAt: Date().addingTimeInterval(-TimeInterval.day)
    )))
}
