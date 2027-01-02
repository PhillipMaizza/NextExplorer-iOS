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
        unsortedMatches.sorted(by: sortOption, sortDirection)
    }

    var unsortedMatches: [TrashItem] {
        let term = searchQuery.trimmingCharacters(in: .whitespaces)
        return term.isEmpty ? items.elements : items.elements.filter { $0.name.localizedStandardContains(term) }
    }

    var searchMiss: String? {
        searchQuery.trimmingCharacters(in: .whitespaces).isEmpty || !unsortedMatches.isEmpty
            ? nil
            : L10n.EmptyState.noSearchMatches(searchQuery)
    }

    var navigationDepth: Int {
        [folder != nil, text.isPresented, folder?.text.isPresented == true].filter(\.self).count
    }

    var isAllSelected: Bool {
        !selectedIDs.isEmpty && selectedIDs.count == unsortedMatches.count
    }

    func tapAction(_ item: TrashItem) -> TrashFeature.Action {
        opensDetails(item) ? .detailsButtonTapped(item) : .itemButtonTapped(item)
    }

    func opensDetails(_ item: TrashItem) -> Bool {
        !isSelecting && !(item.isAvailable && (item.isDirectory || TrashTextPreview.canOpen(name: item.name)))
    }
}
