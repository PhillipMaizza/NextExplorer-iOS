import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient

public extension DownloadQueueFeature {
    struct DownloadJob: Equatable, Sendable, Identifiable {
        public enum Status: Equatable, Sendable {
            case queued, downloading, completed, failed(String)

            var isTerminal: Bool {
                switch self {
                case .completed, .failed: true
                case .queued, .downloading: false
                }
            }

            var isFailed: Bool {
                if case .failed = self {
                    true
                } else {
                    false
                }
            }
        }

        public let id: UUID
        public let item: FileItem
        public var status: Status
        public var receivedBytes: Int64 = 0
        public var expectedBytes: Int64?
        public var startedAt: Date?
        public var bytesPerSecond: Double?
        public var saveTarget: DownloadSaveRequest.Target?
        public var archiveOf: [FileItem] = []
        public var savedURL: URL?

        public init(id: UUID, item: FileItem, status: Status, saveTarget: DownloadSaveRequest.Target? = nil) {
            self.id = id
            self.item = item
            self.status = status
            self.saveTarget = saveTarget
        }

        public var progress: Double? {
            if status == .completed {
                return 1
            }
            return TransferProgress(receivedBytes: receivedBytes, expectedBytes: expectedBytes).fraction
        }

        public var estimatedSecondsRemaining: Double? {
            guard status == .downloading, let expectedBytes, let bytesPerSecond, bytesPerSecond > 0 else { return nil }
            return max(Double(expectedBytes - receivedBytes), 0) / bytesPerSecond
        }

        public var deviceDestination: DeviceSaveDestination {
            #if os(iOS)
                if case let .device(destination)? = saveTarget {
                    return destination
                }
            #endif
            return DeviceSaveDestination.destination(forKind: item.kind)
        }

        public var fileName: String {
            item.isDirectory && !isFolderTreeSave ? "\(item.name).\(Constants.folderArchiveExtension)" : item.name
        }

        private var isFolderTreeSave: Bool {
            #if os(macOS)
                saveTarget != nil
            #else
                false
            #endif
        }
    }

    struct FinishSummary: Equatable, Sendable {
        public var savedCount: Int
        public var failedCount: Int
        public var lastSavedURL: URL?
        public var photosCount = 0
        public var exportURLs: [URL] = []
        public var shareURLs: [URL] = []
    }
}
