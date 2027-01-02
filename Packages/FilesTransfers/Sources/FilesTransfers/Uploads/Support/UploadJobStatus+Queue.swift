import FilesSupport
import Foundation
import Localization

extension TransferJobStatus {
    func queueStatus(progress: Double, detail: @autoclosure () -> String?, destination: String) -> TransferQueueRow
        .Status
    {
        switch self {
        case .queued: .waiting
        case .running: .running(progress: progress, detail: detail())
        case .completed: .done(L10n.Uploads.uploadedTo(Self.destinationLabel(destination)))
        case let .failed(message), let .interrupted(message): .failed(message)
        case let .blocked(message, remedy): .blocked(message, remedy)
        case let .rejected(message): .rejected(message)
        }
    }

    static func destinationLabel(_ path: String) -> String {
        path.isEmpty ? L10n.Browse.locations : (path as NSString).lastPathComponent
    }
}
