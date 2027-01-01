import AppStorageKeys
import CoreModels
import DesignSystem
import FilesSupport
import SampleData
import SwiftUI

private enum Metrics {
    static let pictureRadius: CGFloat = .radiusMedium
    static let pictureInset: CGFloat = .space8
    static let iconSize: CGFloat = .size72
    static let titleLineLimit: Int = 3
}

struct InspectorRename {
    let onCommit: (String) -> Void
    let onCancel: () -> Void
}

struct InspectorHeader: View {
    let item: FileItem
    let subtitle: String
    let serverURL: URL
    var badge: String?
    var shouldShowThumbnails = true
    var localFile: URL?
    var title: String?
    var rename: InspectorRename?

    @AppStorage(AppStorageKeys.showExtensionWhenRenaming) private var shouldShowExtensionWhenRenaming = false

    private var previewKind: InspectorPreview.Kind? {
        shouldShowThumbnails ? InspectorPreview.Kind(item) : nil
    }

    private var hasPicture: Bool {
        localFile != nil || previewKind != nil
    }

    @ViewBuilder
    private var picture: some View {
        #if os(macOS)
            if let localFile {
                MacLocalFilePicture(url: localFile, item: item)
            } else if let previewKind {
                InspectorPreview(item: item, kind: previewKind, serverURL: serverURL)
            }
        #else
            if let previewKind {
                InspectorPreview(item: item, kind: previewKind, serverURL: serverURL)
            }
        #endif
    }

    var body: some View {
        if hasPicture {
            VStack(alignment: .leading, spacing: .space16) {
                picture
                    .frame(maxWidth: .infinity)
                    .frame(height: InspectorMetrics.pictureHeight)
                    .background(Color.regularRow)
                    .clipShape(RoundedRectangle(cornerRadius: Metrics.pictureRadius, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        if let badge {
                            Text(badge)
                                .type(.caption(.semibold))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, .space8)
                                .padding(.vertical, .space2)
                                .background(
                                    Capsule()
                                        .fill(Color.black.opacity(InspectorMetrics.pictureScrimOpacity))
                                )
                                .padding(Metrics.pictureInset)
                        }
                    }
                titles
            }
        } else {
            HStack(alignment: .top, spacing: .space16) {
                icon
                titles
            }
        }
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: .space4) {
            if let rename {
                InlineRenameField(
                    originalName: item.name,
                    isDirectory: item.isDirectory,
                    showsExtension: shouldShowExtensionWhenRenaming,
                    placement: .inspectorTitle,
                    onCommit: rename.onCommit,
                    onCancel: rename.onCancel
                )
            } else {
                Text(title ?? PersonalSpace.displayName(forSegment: item.name, isFirstSegment: item.path.isEmpty))
                    .type(.headline4)
                    .lineLimit(Metrics.titleLineLimit)
                    .regularTextSelection()
            }
            Text(subtitle)
                .type(.body3(.regular), style: .secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, hasPicture ? .zero : .space4)
    }

    private var icon: some View {
        ItemTile(kind: item.kind, isDirectory: item.isDirectory, size: Metrics.iconSize)
    }
}

private enum PreviewFixture {
    static let serverURL = SampleServer.cloudURL
    static let folder = FileItem(
        name: "Invoices",
        path: SampleName.documents,
        dateModified: Date(),
        size: 0,
        kind: FileItem.directoryKind
    )
    static let file = FileItem(
        name: "report.zip",
        path: SampleName.documents,
        dateModified: Date(),
        size: 2_400_000,
        kind: "zip"
    )
    static let image = FileItem(
        name: "portrait.jpg",
        path: SampleName.photos,
        dateModified: Date(),
        size: 2_400_000,
        kind: "jpg"
    )
}

#Preview("Folder") {
    InspectorHeader(item: PreviewFixture.folder, subtitle: "Folder", serverURL: PreviewFixture.serverURL)
        .padding(InspectorMetrics.padding)
        .frame(width: InspectorMetrics.width)
        .background(Color.regularCard)
}

#Preview("File") {
    InspectorHeader(item: PreviewFixture.file, subtitle: "ZIP · 2.4 MB", serverURL: PreviewFixture.serverURL)
        .padding(InspectorMetrics.padding)
        .frame(width: InspectorMetrics.width)
        .background(Color.regularCard)
}

#Preview("Picture") {
    InspectorHeader(
        item: PreviewFixture.image,
        subtitle: "JPG · 2.4 MB",
        serverURL: PreviewFixture.serverURL,
        badge: "4000 × 6000"
    )
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
    .background(Color.regularCard)
}

#Preview("Renaming") {
    InspectorHeader(
        item: PreviewFixture.file,
        subtitle: "ZIP · 2.4 MB",
        serverURL: PreviewFixture.serverURL,
        rename: InspectorRename(onCommit: { _ in }, onCancel: {})
    )
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
    .background(Color.regularCard)
}
