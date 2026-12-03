extension DownloadQueueFeature.DownloadJob {
    func transferStatus(
        detail: @autoclosure () -> String?,
        savedLabel: @autoclosure () -> String
    ) -> TransferQueueRow.Status {
        switch status {
        case .queued: .waiting
        case .downloading: .running(progress: progress, detail: detail())
        case .completed: .done(savedLabel())
        case let .failed(message): .failed(message)
        }
    }
}
