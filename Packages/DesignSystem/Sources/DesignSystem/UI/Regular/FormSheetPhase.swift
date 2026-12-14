public enum FormSheetPhase: Hashable, Sendable, CaseIterable {
    case editing
    case working
    case succeeded

    public init(isWorking: Bool) {
        self = isWorking ? .working : .editing
    }

    var isWorking: Bool {
        self == .working
    }

    var isSuccess: Bool {
        self == .succeeded
    }
}
