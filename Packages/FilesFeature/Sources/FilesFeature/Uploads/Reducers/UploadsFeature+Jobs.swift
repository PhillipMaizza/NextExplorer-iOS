import ComposableArchitecture
import FilesClient
import FilesSupport
import Foundation
import Localization

public extension UploadsFeature {
    struct UploadJob: Equatable, Sendable, TransferJob {
        public let id: UUID
        public let fileURL: URL
        public let fileName: String
        public let destination: String
        public var progress: Double
        public var status: TransferJobStatus
        public var startedAt: Date?
        public var fractionPerSecond: Double?
        public var size: Int64?
        public var autoRetryCount = 0

        var estimatedSecondsRemaining: Double? {
            guard status == .running, let fractionPerSecond, fractionPerSecond > 0 else { return nil }
            return max(1 - progress, 0) / fractionPerSecond
        }
    }

    struct FinishSummary: Equatable, Sendable {
        public var uploadedCount: Int
        public var failedCount: Int
        public var lastDestination: String?
        public var changedPaths: Set<String>
    }
}
