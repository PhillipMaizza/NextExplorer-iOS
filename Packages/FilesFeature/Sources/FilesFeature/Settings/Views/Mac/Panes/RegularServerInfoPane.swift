import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct RegularServerInfoPane: View {
    let availability: ServerAvailability

    var body: some View {
        FormPage {
            RegularServerAvailabilityGroups(availability: availability, showsAddress: true)
        }
    }
}

struct RegularServerAvailabilityGroups: View {
    let availability: ServerAvailability
    let showsAddress: Bool

    var body: some View {
        if availability.isOlder {
            DSNote(L10n.Settings.serverOlderNote, kind: .warning)
        }
        if showsAddress || availability.version != nil {
            FormGroup(showsAddress ? L10n.Settings.rowServer : nil) {
                FormRows {
                    if showsAddress {
                        valueRow(L10n.Settings.serverAddressRow, availability.address)
                    }
                    if let version = availability.version {
                        valueRow(L10n.Settings.serverVersionRow, version)
                    }
                }
            }
        }
        if availability.isOlder {
            VStack(alignment: .leading, spacing: .space8) {
                FormGroup(L10n.Settings.serverNotAvailableHeader) {
                    FormRows {
                        ForEach(availability.missing, id: \.self) { requirement in
                            valueRow(requirement.title, L10n.Settings.serverNeeds(requirement.neededVersion))
                        }
                    }
                }
                FormFootnote(L10n.Settings.serverNotAvailableFooter)
            }
        }
    }

    private func valueRow(_ label: String, _ value: String) -> some View {
        FormRow {
            Text(label).type(.body2(.regular), style: .primaryOnSurface)
        } control: {
            Text(value).type(.body2(.regular), style: .secondary)
        }
    }
}

#Preview("Older server") {
    RegularServerInfoPane(availability: ServerAvailability(
        address: "nas.local",
        version: "3.1.0",
        missing: [.trash, .fileVersions, .archives, .activityLog]
    ))
}

#Preview("Current server") {
    RegularServerInfoPane(availability: ServerAvailability(address: "nas.local", version: "4.0.1", missing: []))
}
