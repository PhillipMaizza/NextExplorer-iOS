import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

extension FavoritesView {
    var table: some View {
        FavoritesTable(store: store, favorites: store.displayedFavorites)
    }

    var listContent: some View {
        let favorites = store.displayedFavorites
        let firstID = favorites.first?.id
        let lastID = favorites.last?.id
        return DSGroupedList {
            if listPhase == .loading {
                if loadingStage == .due {
                    SkeletonFileRows(entries: FavoritesSkeleton.entries)
                }
            } else {
                ForEach(favorites) { favorite in
                    FavoriteListRow(
                        favorite: favorite,
                        isFirst: favorite.id == firstID,
                        isLast: favorite.id == lastID,
                        isSelecting: store.isSelecting,
                        isSelected: store.selectedFavoriteIDs.contains(favorite.id),
                        isKept: store.offlineFavoriteIDs.contains(favorite.id),
                        onToggleSelection: { store.send(.itemSelectionToggled(favorite.id)) },
                        onOpen: { store.send(.rowButtonTapped(favorite)) },
                        onEdit: { store.send(.editButtonTapped(favorite)) },
                        onRemove: { store.send(.removeButtonTapped(favorite)) },
                        contextMenu: { store.contextMenu(for: favorite) }
                    )
                    .removing(store.removingIDs.contains(favorite.id))
                }
                .onMove(perform: store.canReorder ? { store.send(.favoritesMoved($0, $1)) } : nil)
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, .space4, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .modifier(dragToSelect)
        .backgroundGradient(bottomEdge: .faded)
        .scrollPullOffset($pullOffset)
        .dismissKeyboardOnTap()
    }

    var gridContent: some View {
        ScrollView {
            FileGrid(.folders) {
                if listPhase == .loading {
                    if loadingStage == .due {
                        SkeletonGridCells(entries: FavoritesSkeleton.entries)
                    }
                } else {
                    favoriteCells
                }
            }
            .padding(FileGridMetrics.margin)
            .animation(listPhase == .content ? DSMotion.listDiff : nil, value: store.displayedFavorites)
        }
        .modifier(dragToSelect)
        .backgroundGradient(bottomEdge: .faded)
        .scrollPullOffset($pullOffset)
        .dismissKeyboardOnTap()
    }

    var dragToSelect: FavoritesDragToSelect {
        FavoritesDragToSelect(
            isSelecting: store.isSelecting,
            selection: store.selectedFavoriteIDs,
            order: { store.displayedFavorites.map(\.id) },
            onSweep: { store.send(.selectionSwept($0)) }
        )
    }

    var favoriteCells: some View {
        ForEach(store.displayedFavorites) { favorite in
            FavoriteGridCell(
                favorite: favorite,
                isSelecting: store.isSelecting,
                isSelected: store.selectedFavoriteIDs.contains(favorite.id),
                isKept: store.offlineFavoriteIDs.contains(favorite.id),
                onToggleSelection: { store.send(.itemSelectionToggled(favorite.id)) },
                onOpen: { store.send(.rowButtonTapped(favorite)) },
                contextMenu: { store.contextMenu(for: favorite) }
            )
            .removing(store.removingIDs.contains(favorite.id))
        }
    }
}

private extension View {
    func removing(_ isRemoving: Bool) -> some View {
        opacity(isRemoving ? .opacityDim : 1)
            .disabled(isRemoving)
            .animation(DSMotion.stateFade, value: isRemoving)
    }
}
