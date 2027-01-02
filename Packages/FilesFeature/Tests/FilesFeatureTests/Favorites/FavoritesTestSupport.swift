import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
protocol FavoritesTestSupport {}

extension FavoritesTestSupport {
    var serverURL: URL {
        URL(fileURLWithPath: "/")
    }

    func makeFavorite(
        id: String = "1",
        path: String = SampleName.documents,
        label: String? = nil,
        position: Int = 0
    ) -> Favorite {
        Favorite(
            id: id,
            path: path,
            label: label,
            icon: TestValue.folder,
            color: nil,
            position: position,
            createdAt: MockDate.date,
            updatedAt: MockDate.date
        )
    }
}

extension FavoritesFeature.State {
    mutating func syncSearchPaths() {
        search.favoritePaths = favorites.map(\.path)
    }
}

extension FavoritesTestSupport {
    func receiveSearchPaths(_ store: TestStoreOf<FavoritesFeature>, _ favorites: [Favorite]) async {
        await store.receive(\.search.favoritesChanged) { $0.search.favoritePaths = favorites.map(\.path) }
    }

    func receiveRemoval(
        _ store: TestStoreOf<FavoritesFeature>,
        of paths: [String],
        leaving favorites: [Favorite]
    ) async {
        await receiveSearchPaths(store, favorites)
        await store.receive(.delegate(.tab(.favoritesRemoved(paths: paths))))
    }
}
