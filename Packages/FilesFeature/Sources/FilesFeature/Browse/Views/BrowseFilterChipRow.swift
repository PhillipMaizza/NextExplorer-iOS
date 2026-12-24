import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Foundation
import SampleData
import SwiftUI

/// The type chips under the browse header: over search results while searching, over the
/// folder's own items otherwise (shown but locked while picking, so the picks stay what is on
/// screen and an active filter stays visible), and nothing when there is only one kind to show.
struct BrowseFilterChipRow: View {
    let store: StoreOf<BrowseFeature>
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        if store.isSearching {
            if !store.availableSearchCategories.isEmpty {
                SearchFilterChips(
                    availableCategories: store.availableSearchCategories,
                    selectedCategories: store.selectedSearchCategories,
                    onToggle: { store.send(.search(.searchCategoryToggled($0)), animation: DSMotion.listDiff) },
                    onSelectAll: { store.send(.search(.searchFilterCleared), animation: DSMotion.listDiff) }
                )
            }
        } else if !store.availableFolderCategories.isEmpty, isRegularLayout || store.isFolderFilterUsable {
            SearchFilterChips(
                availableCategories: store.availableFolderCategories,
                selectedCategories: store.selectedFolderCategories,
                onToggle: { store.send(.folderCategoryToggled($0), animation: DSMotion.listDiff) },
                onSelectAll: { store.send(.folderFilterCleared, animation: DSMotion.listDiff) }
            )
            .disabled(store.isSelecting)
        } else if !isRegularLayout, !store.isListingKnown, store.phase.errorMessage == nil,
                  !store.directoryPath.isEmpty
        {
            FilterChipsPlaceholder()
        }
    }
}

private struct FilterChipsPlaceholder: View {
    @State private var stage = LoadingStage.initial

    var body: some View {
        ZStack {
            Color.clear.frame(height: .zero)
            if stage == .due {
                SearchFilterChips(
                    availableCategories: [.image, .document],
                    selectedCategories: [],
                    onToggle: { _ in },
                    onSelectAll: {}
                )
                .redacted(reason: .placeholder)
                .shimmering()
                .allowsHitTesting(false)
            }
        }
        .trackingLoading($stage, isLoading: true)
    }
}

@MainActor
private func previewStore(kinds: [String], picked: Set<FileCategory> = []) -> StoreOf<BrowseFeature> {
    var state = BrowseFeature.State(
        serverURL: SampleServer.url,
        directoryPath: "",
        title: "Files"
    )
    state.items = IdentifiedArray(uniqueElements: kinds.enumerated().map { index, kind in
        FileItem(name: "item\(index).\(kind)", path: "", dateModified: Date(), size: 1, kind: kind)
    })
    state.selectedFolderCategories = picked
    return Store(initialState: state) { BrowseFeature() }
}

#Preview("Folder with several kinds") {
    BrowseFilterChipRow(store: previewStore(kinds: ["jpg", "pdf", "mp4"]))
        .padding(.space16)
}

#Preview("A kind picked, dark") {
    BrowseFilterChipRow(store: previewStore(kinds: ["jpg", "pdf", "mp4"], picked: [.image]))
        .padding(.space16)
        .preferredColorScheme(.dark)
}

#Preview("One kind offers nothing") {
    BrowseFilterChipRow(store: previewStore(kinds: ["pdf", "pdf"]))
        .padding(.space16)
}
