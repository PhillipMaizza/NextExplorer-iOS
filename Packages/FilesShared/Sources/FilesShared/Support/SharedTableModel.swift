import CoreModels
import DesignSystem
import FilesShareLinks
import FilesSupport
import Foundation

struct SharedTableModel {
    let state: SharedFeature.State
    let segment: SharedFeature.Segment
    let listPhase: ListPhase

    init(state: SharedFeature.State, segment: SharedFeature.Segment) {
        self.state = state
        self.segment = segment
        listPhase = state.listPhase(for: segment)
    }

    var isByMe: Bool {
        segment == .byMe
    }

    var phase: DataPhase {
        state.phase(for: segment)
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

    func sections(of rows: [SharedTableRow]) -> (active: [SharedTableRow], expired: [SharedTableRow]) {
        (rows.filter { !$0.item.isExpired }, rows.filter(\.item.isExpired))
    }

    func isExpired(_ row: SharedTableRow) -> Bool {
        row.child.map(state.isExpired) ?? row.item.isExpired
    }

    func badges(for row: SharedTableRow) -> [ShareBadge] {
        guard let child = row.child else { return row.item.badges }
        return row.item.badges.filter { $0.id == child.id }
    }

    func opacity(for row: SharedTableRow) -> Double {
        let ids = row.child.map { [$0.id] } ?? row.item.shares.map(\.id)
        return ids.allSatisfy(state.deletingIDs.contains) ? SharedRowMetrics.deletingOpacity : 1
    }
}

extension SharedFeature.State {
    func listPhase(for segment: SharedFeature.Segment) -> ListPhase {
        let phase = phase(for: segment)
        return .derive(
            hasError: phase.errorMessage != nil,
            hasLoaded: phase.hasLoaded,
            isEmpty: isEmpty(for: segment),
            hasNoResults: isSearchWithoutResults(for: segment)
        )
    }
}
