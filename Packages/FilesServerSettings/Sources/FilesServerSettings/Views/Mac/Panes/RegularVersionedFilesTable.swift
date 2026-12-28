import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let versionsWidth: CGFloat = 150
    static let stateWidth: CGFloat = 130
}

struct RegularVersionedFilesTable: View {
    let store: StoreOf<VersionedFilesFeature>

    private var rows: [VersionedFile] {
        store.page == nil ? ServerSettingsPlaceholder.files : Array(store.files)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            DSTableHeader {
                DSTableColumnTitle(L10n.VersionedFiles.pathHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                DSTableColumnTitle(L10n.VersionedFiles.versionsHeader)
                    .frame(width: Metrics.versionsWidth, alignment: .leading)
                DSTableColumnTitle(L10n.VersionedFiles.stateHeader)
                    .frame(width: Metrics.stateWidth, alignment: .trailing)
            }
            if store.files.isEmpty, store.phase == .loaded {
                Text(L10n.VersionedFiles.none)
                    .type(.body2(.regular), style: .secondary)
                    .padding(.horizontal, .space12)
                    .regularMinHeight(.large)
            }
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, file in
                let isExpanded = store.expanded.contains(file.id)
                RegularVersionedFileRow(
                    file: file,
                    isShaded: index.isMultiple(of: 2),
                    isSelected: isExpanded
                ) {
                    store.send(.fileToggled(file.id), animation: DSMotion.listDiff)
                }
                if isExpanded {
                    RegularVersionedFileDetail(store: store, file: file)
                        .padding(.vertical, .space8)
                        .transition(.opacity)
                }
            }
        }
    }
}

private struct RegularVersionedFileRow: View {
    let file: VersionedFile
    let isShaded: Bool
    let isSelected: Bool
    let onSelect: () -> Void

    private var pathText: some View {
        #if os(macOS)
            Text(file.relativePath)
                .type(.body2(.semibold))
                .truncationMode(.middle)
        #else
            VStack(alignment: .leading, spacing: .space2) {
                Text(file.name)
                    .type(.body2(.semibold))
                Text(ServerSettingsMetrics.joined(
                    [VersionedFileWords.zone(file.zone), file.folder].filter { !$0.isEmpty }
                ))
                .type(.body3(.regular), style: .secondary)
                .truncationMode(.middle)
            }
            .padding(.vertical, .space8)
        #endif
    }

    var body: some View {
        DSTableRowButton(isShaded: isShaded, isSelected: isSelected, action: onSelect) {
            HStack(spacing: DSTableMetrics.columnSpacing) {
                HStack(spacing: .space8) {
                    #if os(macOS)
                        ItemIcon(name: file.name, isDirectory: false)
                    #else
                        ItemTile(name: file.name, isDirectory: false)
                    #endif
                    pathText
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(L10n.VersionedFiles.rowSummary(file.versions, ServerSettingsFormat.bytes(file.bytes)))
                    .type(.body2(.regular))
                    .foregroundStyle(Color.secondaryDS)
                    .frame(width: Metrics.versionsWidth, alignment: .leading)
                DSChip(text: VersionedFileWords.state(file.state), tone: file.state.tone)
                    .frame(width: Metrics.stateWidth, alignment: .trailing)
            }
            .lineLimit(1)
            .frame(minHeight: .size40)
        }
    }
}

#Preview("Table") {
    var state = VersionedFilesFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.page = PreviewVersions.page
    state.phase = .loaded
    state.expanded = ["f1"]
    return RegularVersionedFilesTable(store: Store(initialState: state) { EmptyReducer() })
        .padding(.space32)
        .previewCanvasWidth(.table)
        .background(Color.regularCard)
}

#Preview("Table, empty") {
    var state = VersionedFilesFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.page = VersionedFilesPage()
    state.phase = .loaded
    return RegularVersionedFilesTable(store: Store(initialState: state) { EmptyReducer() })
        .padding(.space32)
        .previewCanvasWidth(.table)
        .background(Color.regularCard)
}
