import CoreModels
import DesignSystem
import Localization
import SwiftUI

public struct RegularServerAvailabilityGroups: View {
    let availability: ServerAvailability
    let showsAddress: Bool

    public init(availability: ServerAvailability, showsAddress: Bool) {
        self.availability = availability
        self.showsAddress = showsAddress
    }

    public var body: some View {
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
    FormPage {
        RegularServerAvailabilityGroups(
            availability: ServerAvailability(address: "nas.local", version: "3.1.0", missing: [.trash, .archives]),
            showsAddress: true
        )
    }
}
