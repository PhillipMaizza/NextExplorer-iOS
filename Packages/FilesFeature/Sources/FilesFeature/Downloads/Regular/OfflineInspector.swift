import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

struct OfflineInspector: View {
    let row: OfflineTableRow
    let serverURL: URL
    let onOpen: () -> Void
    let onRemove: () -> Void
    let onClose: () -> Void

    @Dependency(\.offlineFileStore) private var offlineFileStore
    @State private var localFile: URL?
    @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
    @AppStorage(AppStorageKeys.includeTimeInDates) private var shouldIncludeTime = false

    private var item: FileItem {
        switch row {
        case let .pinned(usage):
            let path = usage.root.path as NSString
            return FileItem(
                name: usage.displayName,
                path: usage.parentPath,
                dateModified: usage.copy?.dateModified ?? FileItem.unknownDate,
                size: usage.sizeBytes,
                kind: usage.root.isDirectory ? FileItem.directoryKind : path.pathExtension.lowercased()
            )
        case let .saved(download):
            return FileItem(
                name: download.fileName,
                path: "",
                dateModified: download.modifiedDate,
                size: download.size,
                kind: (download.fileName as NSString).pathExtension.lowercased()
            )
        }
    }

    private var subtitle: String {
        let kind = item.kindTitle
        return [kind, FileSizeFormat.string(item.size)].joined(separator: InspectorMetrics.separator)
    }

    private var modified: String? {
        guard !item.isDirectory, item.hasKnownDate else { return nil }
        let format = DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
        return format.string(from: item.dateModified, includeTime: shouldIncludeTime)
    }

    private var showsLocalFileRows: Bool {
        #if os(macOS)
            localFile != nil && !item.isDirectory
        #else
            false
        #endif
    }

    private var quickActions: [InspectorQuickAction] {
        [
            InspectorQuickAction(icon: IconKit.openInApp, title: L10n.Browse.open, action: onOpen),
            InspectorQuickAction(
                icon: IconKit.delete,
                title: row.removeTitle,
                action: onRemove
            ),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InspectorMetrics.sectionSpacing) {
                InspectorHeader(
                    item: item,
                    subtitle: subtitle,
                    serverURL: serverURL,
                    localFile: localFile,
                    onClose: onClose
                )
                InspectorQuickActions(actions: quickActions, showsMore: showsLocalFileRows) {
                    #if os(macOS)
                        if let localFile {
                            MacLocalFilePanelRows { localFile }
                        }
                    #endif
                }
                InspectorGroup {
                    InspectorRow(L10n.FileInfo.rowSize, FileSizeFormat.string(item.size))
                    InspectorRow(L10n.FileInfo.rowWhere, row.locationText, icon: IconKit.folderFill)
                    if let modified {
                        InspectorRow(L10n.FileInfo.rowModified, modified)
                    }
                }
            }
            .padding(InspectorMetrics.padding)
        }
        .scrollIndicators(.never)
        .defaultScrollAnchor(.top)
        .id(row.id)
        .task(id: row.id) {
            localFile = nil
            let item = item
            let row = row
            let store = offlineFileStore
            let resolved = await Task.detached(priority: .userInitiated) { () -> URL? in
                switch row {
                case .pinned where item.isDirectory: nil
                case .pinned: store.localURLIgnoringStaleness(item)
                case let .saved(download): FileManager.default.fileExists(atPath: download.url.path)
                    ? download.url
                    : nil
                }
            }.value
            guard !Task.isCancelled else { return }
            localFile = resolved
        }
    }
}

struct OfflineInspectorPane: ViewModifier {
    let store: StoreOf<OfflineTabFeature>
    let offlineStore: StoreOf<OfflineManageFeature>
    let pinned: [OfflinePinnedRootUsage]
    let onPreview: (LocalDownload) -> Void
    @Environment(\.isRegularLayout) private var isRegularLayout

    private var row: OfflineTableRow? {
        guard let id = store.inspectedRowID else { return nil }
        let rows = pinned.map(OfflineTableRow.pinned) + store.displayedDownloads.map(OfflineTableRow.saved)
        return rows.first { $0.id == id }
    }

    func body(content: Content) -> some View {
        let row = row
        if isRegularLayout {
            content
                .inspectorPane(isOpen: row != nil, onClose: close) {
                    if let row, let serverURL = store.serverURL {
                        OfflineInspector(
                            row: row,
                            serverURL: serverURL,
                            onOpen: { open(row) },
                            onRemove: { remove(row) },
                            onClose: close
                        )
                    }
                }
                .onChange(of: store.inspectedRowID != nil && row == nil) { _, isGone in
                    if isGone {
                        close()
                    }
                }
        } else {
            content
        }
    }

    private func close() {
        store.send(.tableSelectionChanged([]))
    }

    private func open(_ row: OfflineTableRow) {
        switch row {
        case let .pinned(usage): store.send(.pinnedItemTapped(usage.root))
        case let .saved(download): onPreview(download)
        }
    }

    private func remove(_ row: OfflineTableRow) {
        switch row {
        case let .pinned(usage):
            offlineStore.send(.removeSelectionTapped(paths: [usage.root.path]), animation: DSMotion.listDiff)
        case let .saved(download):
            store.send(.deleteTapped(download))
        }
    }
}

extension StoreOf<OfflineTabFeature> {
    var inspectorToggle: InspectorToggle {
        let isOpen = state.inspectedRowID != nil
        return InspectorToggle(isShown: isOpen, isOpen: isOpen) { [self] in send(.tableSelectionChanged([])) }
    }
}

private enum PreviewFixture {
    static let serverURL = URL(string: "https://cloud.example.com") ?? URL(fileURLWithPath: "/")
    static let folder = OfflineTableRow.pinned(OfflinePinnedRootUsage(
        root: OfflinePinnedRoot(path: "Team Library", isDirectory: true),
        sizeBytes: 16_800_000
    ))
    static let file = OfflineTableRow.pinned(OfflinePinnedRootUsage(
        root: OfflinePinnedRoot(path: "Documents/Welcome.pdf", isDirectory: false),
        sizeBytes: 184_000
    ))
    static let saved = OfflineTableRow.saved(LocalDownload(
        url: URL(fileURLWithPath: "/nonexistent/report.pdf"),
        fileName: "report.pdf",
        size: 2_400_000,
        modifiedDate: .distantPast
    ))

    @MainActor
    static func inspector(_ row: OfflineTableRow) -> some View {
        OfflineInspector(row: row, serverURL: serverURL, onOpen: {}, onRemove: {}, onClose: {})
            .frame(width: InspectorMetrics.width)
            .background(Color.macCard)
    }
}

#Preview("Pinned folder") {
    PreviewFixture.inspector(PreviewFixture.folder)
}

#Preview("Pinned file") {
    PreviewFixture.inspector(PreviewFixture.file)
}

#Preview("Saved earlier") {
    PreviewFixture.inspector(PreviewFixture.saved)
}

extension OfflineTableRow {
    var removeTitle: String {
        switch self {
        case .pinned: L10n.Common.remove
        case .saved: L10n.Common.delete
        }
    }

    var locationText: String {
        switch self {
        case let .pinned(usage): InspectorLocation.trail(parent: usage.parentPath)
        case .saved: L10n.Offline.sectionSavedEarlier
        }
    }
}
