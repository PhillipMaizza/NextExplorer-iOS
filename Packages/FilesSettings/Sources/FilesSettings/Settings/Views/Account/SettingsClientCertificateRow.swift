import ClientCertificateFeature
import CoreModels
import DesignSystem
import Localization
import NXTFoundation
import SwiftUI

/// The Settings row for the client certificate presented to this account's server (mTLS),
/// titled with the installed certificate's name. Opens the shared certificate sheet.
struct SettingsClientCertificateRow: View {
    let name: String?
    let detail: String
    let isDisabled: Bool
    let onTap: () -> Void

    var body: some View {
        Label {
            HStack(spacing: .space8) {
                VStack(alignment: .leading, spacing: .space2) {
                    Text(name ?? L10n.Settings.clientCertificate)
                        .type(.body2(.regular), style: .primaryOnSurface)
                        .lineLimit(1)
                    if name != nil, detail != name {
                        Text(detail).type(.body3(.regular), style: .warning)
                    }
                }
                Spacer(minLength: .zero)
                Button(name == nil ? L10n.Common.add : L10n.Common.change, action: onTap)
                    .buttonStyle(.ds(.secondary, size: .small))
                    .disabled(isDisabled)
            }
        } icon: {
            IconKit.singleSignOn
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.secondaryDS)
                .regularSquare(.size20)
        }
    }
}

@MainActor
private func previewRow(_ status: ClientCertificateFeature.Status) -> some View {
    List {
        SettingsClientCertificateRow(
            name: status == .empty ? nil : SampleName.exampleIPhone,
            detail: status.settingsDetail(now: Date()),
            isDisabled: false
        ) {}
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
