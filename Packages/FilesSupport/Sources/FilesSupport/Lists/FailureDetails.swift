public enum FailureDetails: Equatable, Sendable {
    case hidden, shown

    public mutating func toggle() {
        self = self == .hidden ? .shown : .hidden
    }
}
