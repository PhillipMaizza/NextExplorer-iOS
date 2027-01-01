public enum TransferJobStatus: Equatable, Sendable {
    case queued, running, completed, failed(String), interrupted(String), blocked(String)

    public var isTerminal: Bool {
        switch self {
        case .completed, .failed, .interrupted, .blocked: true
        case .queued, .running: false
        }
    }

    public var isFailed: Bool {
        switch self {
        case .failed, .interrupted, .blocked: true
        case .queued, .running, .completed: false
        }
    }

    public var isInterrupted: Bool {
        if case .interrupted = self {
            true
        } else {
            false
        }
    }
}
