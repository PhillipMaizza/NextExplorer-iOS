public enum FailureDetails: Equatable, Sendable {
    case hidden, shown

    public mutating func toggle() {
        self = switch self {
        case .hidden: .shown
        case .shown: .hidden
        }
    }
}
