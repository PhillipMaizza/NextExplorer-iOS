import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import Localization
import NetworkClient

public extension DownloadQueueFeature {
    struct DownloadJob: Equatable, Sendable, TransferJob {
        public let id: UUID
        let item: FileItem
        public var status: TransferJobStatus
        var receivedBytes: Int64 = 0
        var expectedBytes: Int64?
        public var startedAt: Date?
        var bytesPerSecond: Double?
        var saveTarget: DownloadSaveRequest.Target?
        var archiveOf: [FileItem] = []
        var savedURL: URL?

        public init(
            id: UUID,
            item: FileItem,
            status: TransferJobStatus,
            saveTarget: DownloadSaveRequest.Target? = nil
        ) {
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
            guard status == .running, let expectedBytes, let bytesPerSecond, bytesPerSecond > 0 else { return nil }
            return max(Double(expectedBytes - receivedBytes), 0) / bytesPerSecond
        }

        var deviceDestination: DeviceSaveDestination {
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
        let savedCount: Int
        let failedCount: Int
        var lastSavedURL: URL?
        var photosCount = 0
        var exportURLs: [URL] = []
        var shareURLs: [URL] = []
    }
}
