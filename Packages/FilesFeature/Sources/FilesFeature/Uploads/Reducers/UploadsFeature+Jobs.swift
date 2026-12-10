import ComposableArchitecture
import FilesClient
import FolderPickerFeature
import Foundation
import Localization

public extension UploadsFeature {
    struct UploadJob: Equatable, Sendable, Identifiable {
        public enum Status: Equatable, Sendable {
            case queued, uploading, completed, failed(String), interrupted(String)

            var isTerminal: Bool {
                switch self {
                case .completed, .failed, .interrupted: true
                case .queued, .uploading: false
                }
            }

            var isFailed: Bool {
                switch self {
                case .failed, .interrupted: true
                case .queued, .uploading, .completed: false
                }
            }

            var isInterrupted: Bool {
                if case .interrupted = self {
                    true
                } else {
                    false
                }
            }
        }

        public let id: UUID
        public let fileURL: URL
        public let fileName: String
        public let destination: String
        public var progress: Double
        public var status: Status
        public var startedAt: Date?
        public var fractionPerSecond: Double?
        public var size: Int64?
        public var autoRetryCount = 0

        var estimatedSecondsRemaining: Double? {
            guard status == .uploading, let fractionPerSecond, fractionPerSecond > 0 else { return nil }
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
