public enum ClientCertificateImportError: Error, Equatable, Sendable {
    case wrongPassword
    case invalidFile
    case noIdentity
    case storage
}
