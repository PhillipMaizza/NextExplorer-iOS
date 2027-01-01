import ComposableArchitecture
import FilesClient
import FilesSupport
import Foundation
import Localization

public extension UploadsFeature {
    struct UploadJob: Equatable, Sendable, TransferJob {
        public let upload: PendingUpload
        public var progress: Double
        public var status: TransferJobStatus
        var startedAt: Date?
        var lastProgressAt: Date?
        var fractionPerSecond: Double?
        var autoRetryCount = 0

        public var id: UUID {
            upload.id
        }

        var estimatedSecondsRemaining: Double? {
            guard status == .running, let fractionPerSecond, fractionPerSecond > 0 else { return nil }
            return max(1 - progress, 0) / fractionPerSecond
        }
    }

    struct FinishSummary: Equatable, Sendable {
        public let uploadedCount: Int
        public let failedCount: Int
        public var lastDestination: String?
        public let changedPaths: Set<String>
    }
}
