import CoreModels
import FilesSupport
import SwiftUI

struct FavoritesDragToSelect: ViewModifier {
    let isSelecting: Bool
    let selection: Set<Favorite.ID>
    let order: () -> [Favorite.ID]
    let onSweep: (Set<Favorite.ID>) -> Void

    func body(content: Content) -> some View {
        content.dragToSelect(isEnabled: isSelecting, selection: selection, order: order, onChange: onSweep)
    }
}
