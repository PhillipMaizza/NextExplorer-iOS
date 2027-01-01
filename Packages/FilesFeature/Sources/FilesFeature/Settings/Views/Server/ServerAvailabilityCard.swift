import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct ServerAvailabilityCard: View {
    let availability: ServerAvailability

    var body: some View {
        VStack(alignment: .leading, spacing: .space12) {
            if availability.isOlder {
                DSNote(L10n.Settings.serverOlderNote, kind: .warning)
            }
            if let version = availability.version {
                card { row(L10n.Settings.serverVersionRow, version) }
            }
            if availability.isOlder {
                DSFieldLabel(L10n.Settings.serverNotAvailableHeader)
                card {
                    ForEach(availability.missing, id: \.self) { requirement in
                        row(requirement.title, L10n.Settings.serverNeeds(requirement.neededVersion))
                    }
                }
                Text(L10n.Settings.serverNotAvailableFooter).type(.body3(.regular), style: .secondary)
            }
        }
    }

    private func card(@ViewBuilder _ rows: () -> some View) -> some View {
        VStack(spacing: .space12) {
            rows()
        }
        .padding(.space16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.backgroundSecondary, in: RoundedRectangle(cornerRadius: .radiusCard))
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).type(.body2(.regular), style: .primaryOnSurface)
            Spacer(minLength: .space8)
            Text(value).type(.body2(.regular), style: .secondary)
        }
    }
}

#Preview("Older server") {
    ServerAvailabilityCard(availability: ServerAvailability(
        address: "nas.local",
        version: "3.1.0",
        missing: [.trash, .fileVersions, .archives, .activityLog]
    ))
    .padding()
}

#Preview("Current server") {
    ServerAvailabilityCard(availability: ServerAvailability(address: "nas.local", version: "4.0.1", missing: []))
        .padding()
}
