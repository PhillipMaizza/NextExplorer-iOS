import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

/// Get Info on the Mac: a trailing side panel instead of a sheet, so it can stay open
/// while the selection moves (`BrowseFeature` reloads it for each newly selected row). Laid
/// out like Finder's inspector, in native grouped sections.
struct FileInspector<More: View>: View {
    let item: FileItem
    let metadata: FileMetadata?
    let usage: StorageUsage?
    let errorMessage: String?
    let serverURL: URL
    /// While the Permissions dialog is open; closing it reloads the section.
    var isEditingPermissions = false
    var onEditPermissions: (() -> Void)?
    /// `nil` for a file: only folders can be favorites.
    var isFavorite: Bool?
    var onToggleFavorite: () -> Void = {}
    /// False until the favorites list has loaded, so a toggle cannot re add an existing favorite.
    var isFavoriteToggleEnabled = true
    /// This item's own share links; `nil` until the list has loaded.
    var shares: [Share]?
    /// Opens Create Share Link; `nil` without the right to share.
    var onShare: (() -> Void)?
    var onOpen: (() -> Void)?
    var searchHit: SearchResultItem?
    var onShowInFolder: (() -> Void)?
    var onRetry: () -> Void = {}
    var shouldShowThumbnails = true
    var showsMore = false
    var title: String?
    var rename: InspectorRename?
    var folderTitle: String?
    var canSaveVersionCopy = true
    var versions: VersionsModel?
    let onClose: () -> Void
    @ViewBuilder let more: () -> More

    @Dependency(\.filesClient) private var filesClient
    /// Owner, group and mode come from the permissions endpoint, which metadata leaves out.
    @State private var permissions: FilePermissions?
    @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
    @AppStorage(AppStorageKeys.includeTimeInDates) private var shouldIncludeTime = false

    private var dateFormat: DateDisplayFormat {
        DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
    }

    var body: some View {
        ScrollViewReader { proxy in
            content(proxy)
        }
    }

    private func content(_ proxy: ScrollViewProxy) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InspectorMetrics.sectionSpacing) {
                InspectorHeader(
                    item: item,
                    subtitle: headerSubtitle,
                    serverURL: serverURL,
                    badge: pictureBadge,
                    shouldShowThumbnails: shouldShowThumbnails,
                    title: title,
                    rename: rename,
                    onClose: onClose
                )
                InspectorQuickActions(actions: quickActions, showsMore: showsMore, more: more)
                if let errorMessage {
                    VStack(alignment: .leading, spacing: .space8) {
                        DSNote(errorMessage, kind: .error)
                        Button(L10n.Common.retry, action: onRetry)
                            .buttonStyle(.macDS(.secondary, size: .small))
                    }
                } else if let metadata {
                    loadedSections(metadata, proxy)
                } else {
                    RegularSpinner().frame(maxWidth: .infinity)
                }
            }
            .padding(InspectorMetrics.padding)
        }
        .scrollIndicators(.never)
        .defaultScrollAnchor(.top)
        .id(item.id)
        .task(id: PermissionsLoad(path: item.id, isEditing: isEditingPermissions)) {
            permissions = nil
            try? await Task.sleep(for: InspectorMetrics.followDelay)
            guard !Task.isCancelled else { return }
            let loaded = try? await filesClient.fetchPermissions(serverURL, item.id)
            guard !Task.isCancelled else { return }
            permissions = loaded
        }
    }

    @ViewBuilder
    private func loadedSections(_ metadata: FileMetadata, _ proxy: ScrollViewProxy) -> some View {
        details(metadata)
        if let shares {
            InspectorSharingSection(shares: shares, serverURL: serverURL, onShare: onShare)
        }
        if let versions, let history = versions.history(for: item),
           history.isEnabled || !history.versions.isEmpty
        {
            InspectorVersionsSection(
                model: versions,
                history: history,
                current: item,
                canSaveCopy: canSaveVersionCopy
            ) {
                withAnimation(DSMotion.contentReveal) {
                    proxy.scrollTo(InspectorVersionsSection.anchor, anchor: .top)
                }
            }
            .id(InspectorVersionsSection.anchor)
        }
        if let permissions {
            InspectorPermissionsSection(
                permissions: permissions,
                isDirectory: item.isDirectory,
                onEdit: onEditPermissions
            )
        }
    }

    private var headerSubtitle: String {
        if item.isDirectory, let directory = metadata?.directory {
            let count = Int64(directory.fileCount + directory.dirCount)
            return [item.kindTitle, L10n.Shared.itemCount(count)].joined(separator: InspectorMetrics.separator)
        }
        return item.isDirectory
            ? item.kindTitle
            : [item.kindTitle, Self.bytes(metadata?.size ?? item.size)].joined(separator: InspectorMetrics.separator)
    }

    private var dimensions: String? {
        if let width = metadata?.image?.width ?? metadata?.video?.width,
           let height = metadata?.image?.height ?? metadata?.video?.height
        {
            return "\(width) \u{00D7} \(height)"
        }
        return nil
    }

    private var duration: String? {
        metadata?.video?.duration.map { seconds in
            Duration.seconds(seconds).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
        }
    }

    private var pictureBadge: String? {
        duration ?? dimensions
    }

    private var quickActions: [InspectorQuickAction] {
        var actions: [InspectorQuickAction] = []
        if let onOpen {
            actions.append(InspectorQuickAction(
                icon: IconKit.openInApp,
                title: L10n.Browse.open,
                action: onOpen
            ))
        }
        if let onShowInFolder {
            actions.append(InspectorQuickAction(
                icon: IconKit.folderFill,
                title: L10n.FileInfo.quickShowInFolder,
                action: onShowInFolder
            ))
        }
        if let onShare {
            actions.append(InspectorQuickAction(
                icon: IconKit.link,
                title: L10n.Common.share,
                action: onShare
            ))
        }
        if let isFavorite {
            actions.append(InspectorQuickAction(
                icon: FavoriteToggle(isFavorite: isFavorite).icon,
                title: L10n.FileInfo.quickFavorite,
                isOn: isFavorite,
                isEnabled: isFavoriteToggleEnabled,
                action: onToggleFavorite
            ))
        }
        return actions
    }

    private func date(_ value: Date) -> String {
        dateFormat.string(from: value, includeTime: shouldIncludeTime)
    }

    @ViewBuilder
    private func details(_ metadata: FileMetadata) -> some View {
        InspectorGroup {
            infoRows(metadata)
            matchRows
            InspectorRow(L10n.FileInfo.rowModified, date(metadata.dateModified))
            InspectorRow(L10n.FileInfo.rowCreated, date(metadata.dateCreated))
        }
        if metadata.directory?.isTruncated == true {
            Text(L10n.FileInfo.partialScan).type(.caption(.regular), style: .secondary)
        }
        if let image = metadata.image, image.cameraModel != nil || image.lensModel != nil
            || image.software != nil || image.dateTaken != nil || image.gps != nil
        {
            imageGroup(image)
        }
        if let usage, usage.isMeaningful {
            usageSection(usage)
        }
    }

    @ViewBuilder
    private func infoRows(_ metadata: FileMetadata) -> some View {
        if let directory = metadata.directory {
            InspectorRow(
                L10n.FileInfo.rowContains,
                FolderContentSummary.text(folders: directory.dirCount, files: directory.fileCount)
                    ?? L10n.Shared.itemCount(Int64(0))
            )
            InspectorRow(L10n.FileInfo.rowSize, Self.bytes(directory.totalSize))
        } else {
            InspectorRow(L10n.FileInfo.rowKind, item.kindTitle)
            InspectorRow(L10n.FileInfo.rowSize, Self.bytes(metadata.size))
        }
        if let duration {
            InspectorRow(L10n.FileInfo.rowDuration, duration)
        }
        if let dimensions {
            InspectorRow(L10n.FileInfo.rowDimensions, dimensions)
        }
        InspectorRow(L10n.FileInfo.rowWhere, location, icon: IconKit.folderFill)
    }

    @ViewBuilder
    private var matchRows: some View {
        if let title = searchHit?.matchKind?.title {
            InspectorRow(L10n.FileInfo.rowMatched, title)
        }
        if searchHit?.matchLine != nil, let line = searchHit?.matchLineNumber {
            InspectorRow(L10n.FileInfo.rowLine, line.formatted())
        }
    }

    private func imageGroup(_ image: FileMetadata.ImageMetadata) -> some View {
        InspectorGroup {
            if let model = image.cameraModel {
                InspectorRow(
                    L10n.FileInfo.rowCamera,
                    [image.cameraMake, model].compactMap(\.self).joined(separator: " ")
                )
            }
            if let lensModel = image.lensModel {
                InspectorRow(L10n.FileInfo.rowLens, lensModel)
            }
            if let software = image.software {
                InspectorRow(L10n.FileInfo.rowSoftware, software)
            }
            if let dateTaken = image.dateTaken {
                InspectorRow(L10n.FileInfo.rowDateTaken, date(dateTaken))
            }
            if let gps = image.gps {
                InspectorRow(L10n.FileInfo.rowLocation, String(format: "%.4f, %.4f", gps.lat, gps.lon))
            }
        }
    }

    private func usageSection(_ usage: StorageUsage) -> some View {
        VStack(alignment: .leading, spacing: .space8) {
            InspectorSectionHeader(title: L10n.FileInfo.sectionServerDisk)
            VStack(alignment: .leading, spacing: .space8) {
                RegularProgressBar(value: usage.fraction)
                Text(L10n.FileInfo.diskFreeOf(Self.bytes(usage.free), Self.bytes(usage.capacity)))
                    .type(.body3(.regular), style: .secondary)
            }
            .padding(.space16)
            .macGroupedRows()
        }
    }

    private var location: String {
        folderTitle ?? InspectorLocation.title(parent: InspectorLocation.parent(of: item))
    }

    private static func bytes(_ count: Int64) -> String {
        FileSizeFormat.string(count)
    }
}

private struct PermissionsLoad: Hashable {
    let path: String
    let isEditing: Bool
}

#Preview("Loading") {
    FileInspector(
        item: FileItem(name: SampleName.reportPDF, path: "Docs", dateModified: Date(), size: 2_400_000, kind: "pdf"),
        metadata: nil, usage: nil, errorMessage: nil,
        serverURL: URL(fileURLWithPath: "/"), onEditPermissions: {}, onClose: {}, more: { EmptyView() }
    )
}

#Preview("Loaded") {
    FileInspector(
        item: FileItem(name: SampleName.reportPDF, path: "Docs", dateModified: Date(), size: 2_400_000, kind: "pdf"),
        metadata: FileMetadata(
            path: "Docs/report.pdf", name: SampleName.reportPDF, kind: "pdf", size: 2_400_000,
            dateModified: Date(), dateCreated: Date().addingTimeInterval(-86_400)
        ),
        usage: nil, errorMessage: nil,
        serverURL: URL(fileURLWithPath: "/"), onEditPermissions: {}, onClose: {}, more: { EmptyView() }
    )
}

#Preview("Error") {
    FileInspector(
        item: FileItem(
            name: SampleName.photos,
            path: "",
            dateModified: Date(),
            size: 0,
            kind: FileItem.directoryKind
        ),
        metadata: nil, usage: nil, errorMessage: SampleName.serverUnreachable,
        serverURL: URL(fileURLWithPath: "/"), onEditPermissions: {}, onClose: {}, more: { EmptyView() }
    )
}
