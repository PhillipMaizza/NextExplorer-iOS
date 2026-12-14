import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesShareLinks
import FilesSupport
import Localization
import SwiftUI

struct SharedTableCell: View {
    let model: SharedTableModel
    let column: SharedTableColumns.Column
    let row: SharedTableRow
    let dateFormat: DateDisplayFormat
    let onNeedsSize: () -> Void

    var body: some View {
        content
            .modifier(SharedPlaceholderCell(isActive: model.isLoading))
            .opacity(model.opacity(for: row))
    }

    @ViewBuilder
    private var content: some View {
        switch column {
        case .name:
            SharedNameCell(
                row: row,
                serverURL: model.isByMe ? model.state.serverURL : nil,
                sizedFile: model.state.shareFiles[row.item.shares[0].id],
                onNeedsSize: onNeedsSize,
                isExpired: !model.isLoading && model.isExpired(row)
            )
        case .audience:
            SharedAudienceBadgeRow(
                badges: model.badges(for: row),
                ringColor: Color.backgroundPrimary,
                linkFill: Color.regularSegment
            )
        case .sharer:
            SharedSharerCell(name: row.sharer)
        case .expires:
            SharedExpiryCell(
                expiresAt: row.expiringShare?.expiresAt,
                notice: model.isLoading ? nil : row.expiringShare.flatMap(model.state.expiryNotice(for:)),
                dateFormat: dateFormat
            )
        case .lastOpened:
            secondaryText(SharedShareFacts.lastOpened(row.lastOpenedAt))
        case .downloads:
            secondaryText(row.downloadCount.formatted())
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .trailing)
        case .received:
            secondaryText(dateFormat.string(from: row.createdAt))
        }
    }

    private func secondaryText(_ text: String) -> some View {
        Text(text)
            .lineLimit(1)
            .foregroundStyle(.secondary)
    }
}

#Preview("Cells") {
    let store = sharedPreviewStore()
    let model = SharedTableModel(state: store.state, segment: .byMe)
    let rows = model.rows(placeholders: [], sortOrder: SharedTableColumns.Column.defaultSortOrder(isByMe: true))
    VStack(alignment: .leading, spacing: .space12) {
        ForEach(rows) { row in
            HStack(spacing: .space16) {
                ForEach(SharedTableColumns.Column.displayOrder, id: \.self) { column in
                    SharedTableCell(model: model, column: column, row: row, dateFormat: .system, onNeedsSize: {})
                }
            }
        }
    }
    .padding()
}
