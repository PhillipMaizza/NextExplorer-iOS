import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

struct TrashFolderTable: View {
    let store: StoreOf<TrashFolderFeature>

    @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
    @State private var width = CGFloat.infinity
    #if os(macOS)
        @State private var selection: Set<TrashEntry.ID> = []
        @FocusState private var isFocused: Bool
    #endif

    var body: some View {
        #if os(macOS)
            macTable
        #else
            padTable
        #endif
    }

    @ViewBuilder
    private func cell(_ column: BrowseColumn, _ entry: TrashEntry) -> some View {
        switch column {
        case .name:
            HStack(spacing: .space8) {
                ItemTile(name: entry.name, isDirectory: entry.isDirectory)
                FileNameText(name: entry.name, isDirectory: entry.isDirectory)
                if entry.shareCount > 0 {
                    TableFolderIcon(
                        image: IconKit.link,
                        tint: .secondaryDS,
                        size: BrowseTableMetrics.badgeSize
                    )
                    .accessibilityLabel(L10n.Trash.sharesBadge)
                }
            }
        case .date:
            secondaryText(entry.modifiedAt.map { dateFormat.tableString(from: $0, now: store.now) } ?? "")
        case .size:
            secondaryText(TrashRowText.sizeText(isDirectory: entry.isDirectory, size: entry.size))
                .monospacedDigit()
        case .kind:
            secondaryText(
                entry.isDirectory
                    ? L10n.FileInfo.navigationTitleFolder
                    : TrashRowText.kind(entry.name, isDirectory: false).uppercased()
            )
        }
    }

    @ViewBuilder
    private func menu(_ picked: [TrashEntry]) -> some View {
        if !picked.isEmpty {
            Button { store.send(.restoreButtonTapped(picked)) } label: {
                Label { Text(L10n.Trash.restore) } icon: { IconKit.restore }
            }
            Button { store.send(.restoreToButtonTapped(picked)) } label: {
                Label { Text(L10n.Trash.restoreTo) } icon: { IconKit.restoreTo }
            }
        }
    }

    #if os(iOS)
        private var padTable: some View {
            RegularTable(
                items: Array(store.entries),
                columns: BrowseTableColumns(
                    width: RegularTableMetrics.columnsWidth(in: width, isSelecting: store.isSelecting)
                ).visible.map {
                    RegularTableColumn(id: $0, title: $0.title, width: $0.regularWidth)
                },
                selectedIDs: store.isSelecting ? store.selectedNames : nil,
                onOpen: { store.send(.entryButtonTapped($0)) }
            ) { column, entry in
                cell(column, entry)
            } menu: { entry in
                menu([entry])
            } swipeActions: { entry in
                Button { store.send(.restoreButtonTapped([entry])) } label: {
                    Label { Text(L10n.Trash.restore) } icon: { IconKit.restore }
                }
                .tint(Color.accent)
            }
            .measuredTableWidth($width)
            .disabled(store.restore.isRestoring)
        }
    #endif

    #if os(macOS)
        private var macTable: some View {
            let columns = BrowseTableColumns(width: width)
            return Table(store.entries, selection: $selection) {
                TableColumn(L10n.Sort.name) { entry in
                    cell(.name, entry)
                        .boardTableCell()
                        .rowTag(entry.id)
                }
                .width(min: BrowseTableMetrics.nameColumnCompactWidth)
                if columns.showsDate {
                    TableColumn(L10n.Sort.dateModified) { cell(.date, $0) }
                        .width(BrowseTableMetrics.dateColumnWidth)
                }
                if columns.showsSize {
                    TableColumn(L10n.Sort.size) { cell(.size, $0) }
                        .width(BrowseTableMetrics.sizeColumnWidth)
                }
                if columns.showsKind {
                    TableColumn(L10n.Sort.kind) { cell(.kind, $0) }
                        .width(min: BrowseTableMetrics.kindColumnWidth, max: BrowseTableMetrics.kindColumnMaxWidth)
                }
            }
            .tableContextMenu(selection: selection) { ids in
                menu(entries(ids))
            } primaryAction: { ids in
                open(ids)
            }
            .openShortcut(isEnabled: isFocused) { open(selection) }
            .labelStyle(.titleAndIcon)
            .boardTable()
            .backgroundGradient()
            .measuredTableWidth($width)
            .clipped()
            .focusedWhenOnTop($isFocused)
            .disabled(store.restore.isRestoring)
            .onChange(of: store.entries) { _, entries in
                selection.formIntersection(entries.map(\.id))
            }
        }

        private func open(_ ids: Set<TrashEntry.ID>) {
            if ids.count == 1, let entry = entries(ids).first {
                store.send(.entryButtonTapped(entry))
            }
        }

        private func entries(_ ids: Set<TrashEntry.ID>) -> [TrashEntry] {
            store.entries.filter { ids.contains($0.id) }
        }
    #endif

    private var dateFormat: DateDisplayFormat {
        DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
    }

    private func secondaryText(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(.tableDetail)
            .lineLimit(1)
    }
}

#Preview("Folder") {
    TrashFolderTable(store: TrashPreviewData.folder())
        .frame(width: 900, height: 400)
}

#Preview("Folder, dark") {
    TrashFolderTable(store: TrashPreviewData.folder())
        .frame(width: 900, height: 400)
        .preferredColorScheme(.dark)
}
