import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesServerSettings
import Localization
import SampleData
import SwiftUI

struct RegularServerInfoPane: View {
    let availability: ServerAvailability
    let certificate: StoreOf<ServerCertificateFeature>

    var body: some View {
        FormPage {
            RegularServerAvailabilityGroups(availability: availability)
            if certificate.isAvailable {
                RegularServerCertificateGroup(phase: certificate.phase, actions: certificate.actions)
            }
        }
    }
}

@MainActor
private func serverInfoPreview(version: String, missing: [ServerFeatureRequirement]) -> some View {
    RegularServerInfoPane(
        availability: ServerAvailability(address: "nas.local", version: version, missing: missing),
        certificate: Store(initialState: .init(serverURL: SampleServer.url)) { ServerCertificateFeature() }
    )
}

#Preview("Older server") {
    serverInfoPreview(version: "3.1.0", missing: [.trash, .fileVersions, .archives, .activityLog])
}

#Preview("Current server") {
    serverInfoPreview(version: "4.0.1", missing: [])
}
