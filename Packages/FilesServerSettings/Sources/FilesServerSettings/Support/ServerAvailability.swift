import CoreModels

public struct ServerAvailability: Equatable, Sendable {
    let address: String
    let version: String?
    let missing: [ServerFeatureRequirement]

    public init(address: String, version: String?, missing: [ServerFeatureRequirement]) {
        self.address = address
        self.version = version
        self.missing = missing
    }

    var isOlder: Bool {
        !missing.isEmpty
    }
}
