import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

extension TrashFeature.State {
    var isBusy: Bool {
        confirmPhase.isRunning || restore.isRestoring
    }

    var selectedItems: [TrashItem] {
        items.filter { selectedIDs.contains($0.id) }
    }

    var displayedItems: [TrashItem] {
        let term = searchQuery.trimmingCharacters(in: .whitespaces)
        let matches = term.isEmpty
            ? items.elements
            : items.elements.filter { $0.name.localizedStandardContains(term) }
        return matches.sorted(by: sortOption, sortDirection)
    }

    var searchMiss: String? {
        searchQuery.trimmingCharacters(in: .whitespaces).isEmpty || !displayedItems.isEmpty
            ? nil
            : L10n.EmptyState.noSearchMatches(searchQuery)
    }

    var navigationDepth: Int {
        [folder != nil, text.isPresented, folder?.text.isPresented == true].filter(\.self).count
    }

    var isAllSelected: Bool {
        let shown = displayedItems
        return !shown.isEmpty && selectedIDs.count == shown.count
    }

    func opensDetails(_ item: TrashItem) -> Bool {
        !isSelecting && !(item.isAvailable && (item.isDirectory || TrashTextPreview.canOpen(name: item.name)))
    }
}
