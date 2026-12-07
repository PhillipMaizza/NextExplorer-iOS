import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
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
                SkeletonFileRows(entries: FavoritesSkeleton.entries)
            } else {
                ForEach(favorites) { favorite in
                    FavoriteListRow(
                        store: store,
                        favorite: favorite,
                        isFirst: favorite.id == firstID,
                        isLast: favorite.id == lastID
                    )
                }
                .onMove(perform: store.canReorder ? { store.send(.favoritesMoved($0, $1)) } : nil)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .modifier(FavoritesDragToSelect(store: store))
        .backgroundGradient()
        .scrollPullOffset($pullOffset)
        .dismissKeyboardOnTap()
    }

    var gridContent: some View {
        ScrollView {
            FileGrid(.folders) {
                if listPhase == .loading {
                    SkeletonGridCells(entries: FavoritesSkeleton.entries)
                } else {
                    favoriteCells
                }
            }
            .padding(FileGridMetrics.margin)
            .animation(listPhase == .content ? DSMotion.listDiff : nil, value: store.displayedFavorites)
        }
        .modifier(FavoritesDragToSelect(store: store))
        .backgroundGradient()
        .scrollPullOffset($pullOffset)
        .dismissKeyboardOnTap()
    }

    var favoriteCells: some View {
        ForEach(store.displayedFavorites) { favorite in
            FavoriteGridCell(store: store, favorite: favorite)
        }
    }
}
