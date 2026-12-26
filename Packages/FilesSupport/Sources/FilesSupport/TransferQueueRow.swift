import Foundation

public struct TransferQueueRow: Identifiable {
    public enum Status: Equatable, Sendable {
        case waiting
        case running(progress: Double?, detail: String?)
        case done(String)
        case failed(String)
        case blocked(String, TransferRemedy)
        case rejected(String)

        public var isUnfinished: Bool {
            switch self {
            case .waiting, .running: true
            case .done, .failed, .blocked, .rejected: false
            }
        }
    }

    public let id: UUID
    public let name: String
    public let status: Status
    public var subtitle: String?
    public var file: PickedFile?

    public init(id: UUID, name: String, status: Status, subtitle: String? = nil, file: PickedFile? = nil) {
        self.id = id
        self.name = name
        self.status = status
        self.subtitle = subtitle
        self.file = file
    }
}

public struct TransferQueueSummary {
    public let done: String
    public let failure: String?
    public let timeLeft: String?

    public init(done: String, failure: String?, timeLeft: String?) {
        self.done = done
        self.failure = failure
        self.timeLeft = timeLeft
    }
}
