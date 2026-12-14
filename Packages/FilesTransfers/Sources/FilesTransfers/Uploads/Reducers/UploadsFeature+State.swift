import ComposableArchitecture
import FilesClient
import Foundation
import Localization

public extension UploadsFeature.State {
    var barTitle: String {
        if remainingCount <= 1, let name = currentJob?.fileName {
            return L10n.Uploads.barTitleOne(name)
        }
        return L10n.Uploads.barTitleMany(remainingCount)
    }

    var overallProgress: Double? {
        guard !jobs.isEmpty else { return nil }
        let inFlight = jobs.filter { $0.status == .running }.map(\.progress).reduce(0, +)
        return (Double(completedCount) + inFlight) / Double(jobs.count)
    }

    var estimatedSecondsRemaining: Double? {
        guard let current = currentJob, let fileSeconds = current.estimatedSecondsRemaining,
              let rate = current.fractionPerSecond else { return nil }
        let queued = jobs.count(where: { $0.status == .queued })
        return fileSeconds + Double(queued) / rate
    }
}
