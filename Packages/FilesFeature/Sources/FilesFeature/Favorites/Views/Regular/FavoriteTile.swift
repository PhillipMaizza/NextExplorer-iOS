import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import SampleData
import SwiftUI

struct FavoriteTile: View {
    let favorite: Favorite

    var body: some View {
        FolderTile(
            size: BrowseTableMetrics.tileSize,
            glyph: FavoriteIcon.rowSymbol(for: favorite.icon),
            tint: FavoriteColor.resolve(favorite.color) ?? Color.accent
        )
        .symbolVariant(FavoriteIcon.isFilled(favorite.icon) ? .fill : .none)
    }
}

enum FavoritePreviewData {
    @MainActor
    static func store(dependencies: ((inout DependencyValues) -> Void)? = nil) -> StoreOf<FavoritesFeature> {
        Store(
            initialState: FavoritesFeature.State(serverURL: SampleServer.url),
            reducer: { FavoritesFeature() },
            withDependencies: dependencies
        )
    }

    static let favorites = [
        Favorite(
            id: "1",
            path: "/Documents/Projects",
            label: SampleName.projects,
            icon: "outline:StarIcon",
            color: nil,
            position: 0,
            createdAt: .distantPast,
            updatedAt: .distantPast
        ),
        Favorite(
            id: "2",
            path: "/Photos/2026",
            label: nil,
            icon: "solid:HeartIcon",
            color: "blue",
            position: 1,
            createdAt: .distantPast,
            updatedAt: .distantPast
        ),
    ]
}

#Preview("Favorite tiles") {
    HStack(spacing: .space16) {
        ForEach(FavoritePreviewData.favorites) { FavoriteTile(favorite: $0) }
    }
    .padding()
    .background(Color.regularCard)
}
