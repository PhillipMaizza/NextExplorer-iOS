import CoreModels
import FilesClient
import Foundation

public enum OfflinePreviewData {
    public static let pinned = [
        OfflinePinnedRootUsage(
            root: OfflinePinnedRoot(path: SampleName.documents, isDirectory: true),
            sizeBytes: 45_000_000
        ),
        OfflinePinnedRootUsage(
            root: OfflinePinnedRoot(path: "Photos/trip.jpg", isDirectory: false),
            sizeBytes: 3_200_000
        ),
    ]

    public static let saved = [
        LocalDownload(
            url: URL(fileURLWithPath: "/tmp/report.pdf"),
            fileName: SampleName.reportPDF,
            size: 1_200_000,
            modifiedDate: Date()
        ),
    ]
}
