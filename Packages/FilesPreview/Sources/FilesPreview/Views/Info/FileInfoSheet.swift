import CoreModels
import DesignSystem
import FilesSupport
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
public struct FileInfoSheet<Footer: View>: View {
    let item: FileItem
    let metadata: FileMetadata?
    /// Server disk figures for a directory, when the server reported them.
    var usage: StorageUsage?
    let errorMessage: String?
    var serverURL: URL?
    var onRetry: (() -> Void)?
    var isDateCreatedPending = false
    let onDismiss: () -> Void
    @ViewBuilder var footer: () -> Footer

    public init(
        item: FileItem,
        metadata: FileMetadata?,
        usage: StorageUsage? = nil,
        errorMessage: String?,
        serverURL: URL? = nil,
        onRetry: (() -> Void)? = nil,
        isDateCreatedPending: Bool = false,
        onDismiss: @escaping () -> Void,
        @ViewBuilder footer: @escaping () -> Footer
    ) {
        self.item = item
        self.metadata = metadata
        self.usage = usage
        self.errorMessage = errorMessage
        self.serverURL = serverURL
        self.onRetry = onRetry
        self.isDateCreatedPending = isDateCreatedPending
        self.onDismiss = onDismiss
        self.footer = footer
    }

    public var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction, isResizable: false) {
            content
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Constants.contentSpacing) {
            DSItemSheetHeader(
                title: item.name,
                titleLength: .full,
                subtitle: InspectorLocation.trail(parent: item.path),
                closeAccessibilityLabel: L10n.Common.close,
                onClose: onDismiss
            ) {
                FileTile(item: item, serverURL: serverURL, size: EmptyGuideTile.cardSize)
            }

            if let errorMessage {
                DSNote(
                    errorMessage,
                    kind: .error,
                    actionTitle: onRetry == nil ? nil : L10n.Common.retry,
                    actionStyle: .link,
                    action: { onRetry?() }
                )
            } else if let metadata {
                FileInfoDetails(
                    metadata: metadata,
                    usage: usage,
                    isDateCreatedPending: isDateCreatedPending
                )
            }
            footer()
        }
        .padding(.horizontal, Constants.horizontalPadding)
        .padding(.top, Constants.topPadding)
        .padding(.bottom, Constants.bottomPadding)
    }
}

public extension FileInfoSheet where Footer == EmptyView {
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
    let sample = FolderInfoSample(
        name: SampleName.photos,
        usedBytes: 10 * Int64(ByteSize.mebibyte),
        fileCount: 42,
        dirCount: 3
    )
    return Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: sample.item,
                metadata: sample.metadata,
                errorMessage: nil,
                onDismiss: {}
            )
        }
}

#Preview("Folder with server disk") {
    let sample = FolderInfoSample(
        name: SampleName.media,
        usedBytes: 41 * Int64(ByteSize.gibibyte),
        fileCount: 1_200,
        dirCount: 60
    )
    return Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: sample.item,
                metadata: sample.metadata,
                usage: FolderInfoSample(
                    name: SampleName.media,
                    usedBytes: 41 * Int64(ByteSize.gibibyte),
                    fileCount: 1_200,
                    dirCount: 60
                ).usage,
                errorMessage: nil,
                onDismiss: {}
            )
        }
}

#Preview("Folder with server disk: filling up") {
    let sample = FolderInfoSample(
        name: SampleName.projects,
        usedBytes: 78 * Int64(ByteSize.gibibyte),
        fileCount: 320,
        dirCount: 40
    )
    return Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: sample.item,
                metadata: sample.metadata,
                usage: FolderInfoSample(
                    name: SampleName.projects,
                    usedBytes: 78 * Int64(ByteSize.gibibyte),
                    fileCount: 320,
                    dirCount: 40
                ).usage,
                errorMessage: nil,
                onDismiss: {}
            )
        }
}

#Preview("Folder with server disk: nearly full") {
    let sample = FolderInfoSample(
        name: SampleName.backups,
        usedBytes: 94 * Int64(ByteSize.gibibyte),
        fileCount: 8,
        dirCount: 0
    )
    return Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoSheet(
                item: sample.item,
                metadata: sample.metadata,
                usage: FolderInfoSample(
                    name: SampleName.backups,
                    usedBytes: 94 * Int64(ByteSize.gibibyte),
                    fileCount: 8,
                    dirCount: 0
                ).usage,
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
                errorMessage: SampleName.serverUnreachable,
                onDismiss: {}
            )
        }
}
