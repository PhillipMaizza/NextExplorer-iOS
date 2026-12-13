public enum TransferJobStatus: Equatable, Sendable {
    case queued, running, completed, failed(String), interrupted(String)

    public var isTerminal: Bool {
        switch self {
        case .completed, .failed, .interrupted: true
        case .queued, .running: false
        }
    }

    public var isFailed: Bool {
        switch self {
        case .failed, .interrupted: true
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
