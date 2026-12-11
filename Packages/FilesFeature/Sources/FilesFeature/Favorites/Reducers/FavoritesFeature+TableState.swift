import CoreModels
import Foundation

extension FavoritesFeature.State {
    func ordered(_ shown: [Favorite], by order: [KeyPathComparator<Favorite>]) -> [Favorite] {
        order.isEmpty ? shown : shown.sorted(using: order)
    }

    func canReorder(under order: [KeyPathComparator<Favorite>]) -> Bool {
        order.isEmpty && canReorder
    }

    func move(of draggedID: String?, onto targetID: String) -> (source: IndexSet, destination: Int)? {
        let orderedIDs = favorites.map(\.id)
        guard canReorder,
              let draggedID,
              draggedID != targetID,
              let source = orderedIDs.firstIndex(of: draggedID),
              let target = orderedIDs.firstIndex(of: targetID)
        else { return nil }
        return (IndexSet(integer: source), source < target ? target + 1 : target)
    }
}
