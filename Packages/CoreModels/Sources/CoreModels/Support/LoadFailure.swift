public enum LoadFailure: Equatable, Sendable {
    case unreachable
    case serverProblem
    case noAccess
    case clientCertificate
    case sessionExpired
    case other
}
