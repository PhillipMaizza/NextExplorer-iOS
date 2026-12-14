import CoreModels
import DesignSystem
import FilesServerSettings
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
