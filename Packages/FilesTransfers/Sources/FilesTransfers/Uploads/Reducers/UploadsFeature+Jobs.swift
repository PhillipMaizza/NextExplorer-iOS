import ComposableArchitecture
import FilesClient
import FilesSupport
import Foundation
import Localization

public extension UploadsFeature {
    struct UploadJob: Equatable, Sendable, TransferJob {
        public let id: UUID
        let fileURL: URL
        public let fileName: String
        let destination: String
        public var progress: Double
        public var status: TransferJobStatus
        var startedAt: Date?
        var fractionPerSecond: Double?
        var size: Int64?
        var autoRetryCount = 0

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
