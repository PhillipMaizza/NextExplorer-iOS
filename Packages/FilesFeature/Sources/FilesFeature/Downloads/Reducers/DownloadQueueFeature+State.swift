import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient

extension DownloadQueueFeature.State {
    public var isActive: Bool {
        jobs.contains { !$0.status.isTerminal }
    }

    public var failedCount: Int {
        jobs.filter(\.status.isFailed).count
    }

    public var isBarVisible: Bool {
        isActive || failedCount > 0
    }

    var currentJob: DownloadQueueFeature.DownloadJob? {
        jobs.first { $0.status == .downloading }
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

    var savedCount: Int {
        jobs.filter { $0.status == .completed }.count
    }

    var barTitle: String {
        if remainingCount <= 1, let name = currentJob?.fileName {
            return L10n.DownloadQueue.barTitleOne(name)
        }
        return L10n.DownloadQueue.barTitleMany(remainingCount)
    }

    var overallProgress: Double? {
        guard !jobs.isEmpty else { return nil }
        return (Double(savedCount) + (currentJob?.progress ?? .zero)) / Double(jobs.count)
    }

    var lastSavedURL: URL? {
        jobs.last { $0.status == .completed && $0.savedURL != nil }?.savedURL
    }
}
