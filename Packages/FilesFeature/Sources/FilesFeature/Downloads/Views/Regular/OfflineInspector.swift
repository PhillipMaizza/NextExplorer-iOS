import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import FilesTransfers
import Localization
import SampleData
import SwiftUI

struct OfflineInspector: View {
    let row: OfflineTableRow
    let serverURL: URL
    let localFile: URL?
    let onOpen: () -> Void
    let onRemove: () -> Void

    @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
    @AppStorage(AppStorageKeys.includeTimeInDates) private var shouldIncludeTime = false

    private var item: FileItem {
        row.inspectorItem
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
                    localFile: localFile
                )
                InspectorQuickActions(actions: quickActions, showsMore: showsLocalFileRows) {
                    #if os(macOS)
                        if let localFile {
                            MacLocalFilePanelRows(perform: MacLocalFileAction.performer { localFile })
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
                            localFile: store.inspectedLocalFileURL,
                            onOpen: { open(row) },
                            onRemove: { remove(row) }
                        )
                        .task(id: row.id) { store.send(.inspectedLocalFileRequested(row)) }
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
        case let .pinned(usage): store.send(.pinnedItemButtonTapped(usage.root))
        case let .saved(download): onPreview(download)
        }
    }

    private func remove(_ row: OfflineTableRow) {
        switch row {
        case let .pinned(usage):
            offlineStore.send(.removeSelectionButtonTapped(paths: [usage.root.path]), animation: DSMotion.listDiff)
        case let .saved(download):
            store.send(.savedFile(.deleteButtonTapped(download)))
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
    static let serverURL = SampleServer.cloudURL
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
        fileName: SampleName.reportPDF,
        size: 2_400_000,
        modifiedDate: .distantPast
    ))

    @MainActor
    static func inspector(_ row: OfflineTableRow) -> some View {
        OfflineInspector(row: row, serverURL: serverURL, localFile: nil, onOpen: {}, onRemove: {})
            .frame(width: InspectorMetrics.width)
            .background(Color.regularCard)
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
