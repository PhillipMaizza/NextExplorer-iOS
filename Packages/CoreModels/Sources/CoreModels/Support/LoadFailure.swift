public enum LoadFailure: Equatable, Sendable {
    case unreachable
    case serverProblem
    case noAccess
    case other
}
