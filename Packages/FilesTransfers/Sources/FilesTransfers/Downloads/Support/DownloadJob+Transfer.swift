import FilesSupport

extension DownloadQueueFeature.DownloadJob {
    func transferStatus(
        detail: @autoclosure () -> String?,
        savedLabel: @autoclosure () -> String
    ) -> TransferQueueRow.Status {
        switch status {
        case .queued: .waiting
        case .running: .running(progress: progress, detail: detail())
        case .completed: .done(savedLabel())
        case let .failed(message), let .interrupted(message): .failed(message)
        case let .blocked(message, remedy): .blocked(message, remedy)
        case let .rejected(message): .rejected(message)
        }
    }
}
