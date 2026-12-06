import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let contentSpacing: CGFloat = .space24
    static let horizontalPadding: CGFloat = .space24
    static let topPadding: CGFloat = .space24
    static let bottomPadding: CGFloat = .space24
}

/// "Get Info" sheet for a single file/folder: everything `GET /api/metadata/*` actually
/// returns (`backend/src/routes/metadata.js`): there's no owner/group/permissions data
/// anywhere in that response, so this deliberately doesn't show fields the real server
/// can't back up.
///
/// Deliberately presented only once the fetch has actually resolved (success or failure):
/// see `BrowseContentView.InfoSheetPhase` and `FileInfoLoadingSheet`, which is shown instead
/// while the fetch is still in flight.
struct FileInfoSheet<Footer: View>: View {
    let item: FileItem
    let metadata: FileMetadata?
    /// Server disk figures for a directory, when the server reported them.
    var usage: StorageUsage?
    let errorMessage: String?
    let onDismiss: () -> Void
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        DSDynamicHeightSheet {
            content
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Constants.contentSpacing) {
            DSSheetHeader(
                icon: item.typeIcon,
                title: item.name,
                closeAccessibilityLabel: L10n.Common.close,
                onClose: onDismiss
            )

            if let errorMessage {
                DSErrorCard(errorMessage)
            } else if let metadata {
                FileInfoDetails(metadata: metadata, usage: usage)
            }
            footer()
        }
        .padding(.horizontal, Constants.horizontalPadding)
        .padding(.top, Constants.topPadding)
        .padding(.bottom, Constants.bottomPadding)
    }
}

extension FileInfoSheet where Footer == EmptyView {
    init(
        item: FileItem,
        metadata: FileMetadata?,
        usage: StorageUsage? = nil,
        errorMessage: String?,
        onDismiss: @escaping () -> Void
    ) {
        self.init(
            item: item,
            metadata: metadata,
            usage: usage,
            errorMessage: errorMessage,
            onDismiss: onDismiss,
            footer: { EmptyView() }
        )
    }
}

#Preview("Folder") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: FileItem(
                    name: SampleName.photos,
                    path: "",
                    dateModified: Date(),
                    size: 0,
                    kind: FileItem.directoryKind
                ),
                metadata: FileMetadata(
                    path: SampleName.photos,
                    name: SampleName.photos,
                    kind: FileItem.directoryKind,
                    size: 4_096,
                    dateModified: Date(),
                    dateCreated: Date().addingTimeInterval(-86_400 * 30),
                    directory: FileMetadata.DirectorySummary(
                        totalSize: 10_485_760,
                        fileCount: 42,
                        dirCount: 3,
                        isTruncated: false
                    )
                ),
                errorMessage: nil,
                onDismiss: {}
            )
        }
}

#Preview("Folder with server disk") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: FileItem(name: "Media", path: "", dateModified: Date(), size: 0, kind: FileItem.directoryKind),
                metadata: FileMetadata(
                    path: "Media",
                    name: "Media",
                    kind: FileItem.directoryKind,
                    size: 4_096,
                    dateModified: Date(),
                    dateCreated: Date().addingTimeInterval(-86_400 * 120),
                    directory: FileMetadata.DirectorySummary(
                        totalSize: 41_000_000_000,
                        fileCount: 1_200,
                        dirCount: 60,
                        isTruncated: false
                    )
                ),
                usage: StorageUsage(path: "Media", size: 41_000_000_000, free: 59_000_000_000, total: 100_000_000_000),
                errorMessage: nil,
                onDismiss: {}
            )
        }
}

#Preview("Folder with server disk: filling up") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: FileItem(
                    name: SampleName.projects,
                    path: "",
                    dateModified: Date(),
                    size: 0,
                    kind: FileItem.directoryKind
                ),
                metadata: FileMetadata(
                    path: SampleName.projects, name: SampleName.projects, kind: FileItem.directoryKind,
                    size: 4_096,
                    dateModified: Date(), dateCreated: Date(),
                    directory: FileMetadata.DirectorySummary(
                        totalSize: 78_000_000_000,
                        fileCount: 320,
                        dirCount: 40,
                        isTruncated: false
                    )
                ),
                usage: StorageUsage(
                    path: SampleName.projects,
                    size: 78_000_000_000,
                    free: 22_000_000_000,
                    total: 100_000_000_000
                ),
                errorMessage: nil,
                onDismiss: {}
            )
        }
}

#Preview("Folder with server disk: nearly full") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: FileItem(
                    name: SampleName.backups,
                    path: "",
                    dateModified: Date(),
                    size: 0,
                    kind: FileItem.directoryKind
                ),
                metadata: FileMetadata(
                    path: SampleName.backups, name: SampleName.backups, kind: FileItem.directoryKind, size: 4_096,
                    dateModified: Date(), dateCreated: Date(),
                    directory: FileMetadata.DirectorySummary(
                        totalSize: 94_000_000_000,
                        fileCount: 8,
                        dirCount: 0,
                        isTruncated: false
                    )
                ),
                usage: StorageUsage(
                    path: SampleName.backups,
                    size: 94_000_000_000,
                    free: 6_000_000_000,
                    total: 100_000_000_000
                ),
                errorMessage: nil,
                onDismiss: {}
            )
        }
}

#Preview("Image with EXIF") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: FileItem(
                    name: SampleName.vacationJPG,
                    path: "",
                    dateModified: Date(),
                    size: 2_400_000,
                    kind: "jpg"
                ),
                metadata: FileMetadata(
                    path: "Photos/vacation.jpg",
                    name: SampleName.vacationJPG,
                    kind: "jpg",
                    size: 2_400_000,
                    dateModified: Date(),
                    dateCreated: Date(),
                    image: FileMetadata.ImageMetadata(
                        width: 4032, height: 3024, cameraMake: "Apple", cameraModel: "iPhone 15 Pro",
                        dateTaken: Date(), gps: FileMetadata.ImageMetadata.GPSCoordinate(lat: 37.3349, lon: -122.0090)
                    )
                ),
                errorMessage: nil,
                onDismiss: {}
            )
        }
}

#Preview("Video") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: FileItem(
                    name: SampleName.clipMP4,
                    path: "",
                    dateModified: Date(),
                    size: 9_000_000,
                    kind: "mp4"
                ),
                metadata: FileMetadata(
                    path: "Videos/clip.mp4",
                    name: SampleName.clipMP4,
                    kind: "mp4",
                    size: 9_000_000,
                    dateModified: Date(),
                    dateCreated: Date(),
                    video: FileMetadata.VideoMetadata(width: 1920, height: 1080, duration: 125)
                ),
                errorMessage: nil,
                onDismiss: {}
            )
        }
}

#Preview("Plain file") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: FileItem(name: SampleName.notesText, path: "", dateModified: Date(), size: 128, kind: "txt"),
                metadata: FileMetadata(
                    path: SampleName.notesText,
                    name: SampleName.notesText,
                    kind: "txt",
                    size: 128,
                    dateModified: Date(),
                    dateCreated: Date()
                ),
                errorMessage: nil,
                onDismiss: {}
            )
        }
}

#Preview("Error") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: FileItem(name: SampleName.notesText, path: "", dateModified: Date(), size: 128, kind: "txt"),
                metadata: nil,
                errorMessage: "Couldn't reach the server.",
                onDismiss: {}
            )
        }
}
