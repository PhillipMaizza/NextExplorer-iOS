public enum TransferJobStatus: Equatable, Sendable {
    case queued, running, completed, failed(String), interrupted(String)

    var isTerminal: Bool {
        switch self {
        case .completed, .failed, .interrupted: true
        case .queued, .running: false
        }
    }

    var isFailed: Bool {
        switch self {
        case .failed, .interrupted: true
        case .queued, .running, .completed: false
        }
    }

    var isInterrupted: Bool {
        if case .interrupted = self {
            true
        } else {
            false
        }
    }
}
