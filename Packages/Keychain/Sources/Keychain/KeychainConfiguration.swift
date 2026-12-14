public struct KeychainConfiguration: Sendable {
    let service: String
    var accessGroup: String?

    public init(service: String, accessGroup: String? = nil) {
        self.service = service
        self.accessGroup = accessGroup
    }

    public static let `default` = KeychainConfiguration(service: "app.nextplorer.session")
}
