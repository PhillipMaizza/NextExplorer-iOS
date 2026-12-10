public enum FormSheetPhase: Hashable, Sendable, CaseIterable {
    case editing
    case working
    case succeeded

    public init(isWorking: Bool) {
        self = isWorking ? .working : .editing
    }

    public var isWorking: Bool {
        self == .working
    }

    public var isSuccess: Bool {
        self == .succeeded
    }
}
