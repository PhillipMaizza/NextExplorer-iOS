public struct KeychainConfiguration: Sendable {
    public var service: String
    public var accessGroup: String?

    public init(service: String, accessGroup: String? = nil) {
        self.service = service
        self.accessGroup = accessGroup
    }

    public static let `default` = KeychainConfiguration(service: "app.nextplorer.session")
}
