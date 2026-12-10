import ComposableArchitecture
import FilesClient
import FolderPickerFeature
import Foundation
import Localization

extension UploadsFeature.State {
    public var isActive: Bool {
        jobs.contains { !$0.status.isTerminal }
    }

    public var failedCount: Int {
        jobs.filter(\.status.isFailed).count
    }

    public var isBarVisible: Bool {
        isActive || failedCount > 0
    }

    var currentJob: UploadsFeature.UploadJob? {
        jobs.first { $0.status == .uploading }
    }

    var completedCount: Int {
        jobs.filter { $0.status == .completed }.count
    }

    var hasClearableJobs: Bool {
        jobs.contains { $0.status.isTerminal }
    }

    var hasCompletedJobs: Bool {
        jobs.contains { $0.status == .completed }
    }

    var remainingCount: Int {
        jobs.filter { !$0.status.isTerminal }.count
    }

    var barTitle: String {
        if remainingCount <= 1, let name = currentJob?.fileName {
            return L10n.Uploads.barTitleOne(name)
        }
        return L10n.Uploads.barTitleMany(remainingCount)
    }

    var overallProgress: Double? {
        guard !jobs.isEmpty else { return nil }
        let inFlight = jobs.filter { $0.status == .uploading }.map(\.progress).reduce(0, +)
        return (Double(completedCount) + inFlight) / Double(jobs.count)
    }

    var estimatedSecondsRemaining: Double? {
        guard let current = currentJob, let fileSeconds = current.estimatedSecondsRemaining,
              let rate = current.fractionPerSecond else { return nil }
        let queued = jobs.filter { $0.status == .queued }.count
        return fileSeconds + Double(queued) / rate
    }
}
