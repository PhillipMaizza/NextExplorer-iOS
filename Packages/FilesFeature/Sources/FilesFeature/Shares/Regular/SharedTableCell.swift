import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct SharedTableModel {
    let state: SharedFeature.State
    let segment: SharedFeature.Segment

    var isByMe: Bool {
        segment == .byMe
    }

    var phase: DataPhase {
        state.phase(for: segment)
    }

    var listPhase: ListPhase {
        .derive(
            hasError: phase.errorMessage != nil,
            hasLoaded: phase.hasLoaded,
            isEmpty: state.isEmpty(for: segment),
            hasNoResults: state.isSearchWithoutResults(for: segment)
        )
    }

    var isLoading: Bool {
        listPhase == .loading
    }

    func rows(
        placeholders: [SharedFeature.Item],
        sortOrder: [KeyPathComparator<SharedTableRow>]
    ) -> [SharedTableRow] {
        (isLoading ? placeholders : state.items(for: segment))
            .map { item in
                var row = SharedTableRow(
                    item: item,
                    expiringShare: state.nearestExpiringShare(in: item),
                    sharer: isByMe ? "" : state.sharedByLabel(for: item.shares[0])
                )
                row.children?.sort(using: sortOrder)
                return row
            }
            .sorted(using: sortOrder)
    }

    func isExpired(_ row: SharedTableRow) -> Bool {
        row.child.map(state.isExpired) ?? row.item.isExpired
    }

    func badges(for row: SharedTableRow) -> [SharedFeature.ShareBadge] {
        guard let child = row.child else { return row.item.badges }
        return row.item.badges.filter { $0.id == child.id }
    }

    func opacity(for row: SharedTableRow) -> Double {
        let ids = row.child.map { [$0.id] } ?? row.item.shares.map(\.id)
        return ids.allSatisfy(state.deletingIDs.contains) ? SharedRowMetrics.deletingOpacity : 1
    }
}

struct SharedTableCell: View {
    let store: StoreOf<SharedFeature>
    let model: SharedTableModel
    let column: SharedTableColumns.Column
    let row: SharedTableRow
    let dateFormat: DateDisplayFormat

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
                serverURL: model.isByMe ? store.serverURL : nil,
                sizedFile: store.shareFiles[row.item.shares[0].id],
                onNeedsSize: { store.send(.shareFileNeeded(row.item.shares[0])) },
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
                    SharedTableCell(store: store, model: model, column: column, row: row, dateFormat: .system)
                }
            }
        }
    }
    .padding()
}
