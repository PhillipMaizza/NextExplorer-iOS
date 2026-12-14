import CoreModels

struct ServerAvailability: Equatable {
    let address: String
    let version: String?
    let missing: [ServerFeatureRequirement]

    var isOlder: Bool {
        !missing.isEmpty
    }
}
