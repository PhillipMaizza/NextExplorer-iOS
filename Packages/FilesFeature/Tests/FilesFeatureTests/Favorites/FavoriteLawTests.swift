import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FavoriteLawTests {
    private nonisolated static let favorite = Favorite(
        id: "1",
        path: SampleName.documents,
        label: nil,
        icon: TestValue.folder,
        color: nil,
        position: 0,
        createdAt: MockDate.date,
        updatedAt: MockDate.date
    )

    private nonisolated static func favorites() -> FavoritesFeature.State {
        var state = FavoritesFeature.State(serverURL: TestHost.serverURL)
        state.favorites = [favorite]
        state.phase = .loaded
        state.isSelecting = true
        state.selectedFavoriteIDs = [favorite.id]
        return state
    }

    private nonisolated static func edited() -> FavoriteEditFeature.State {
        var state = FavoriteEditFeature.State(serverURL: TestHost.serverURL, favorite: favorite)
        state.nameDraft = TestFolder.trips
        return state
    }

    @Test(arguments: [
        ChangeLaw<FavoriteEditFeature>(
            \.saveResponse, state: edited(), path: [.saveButtonTapped]
        ) { values, held in
            values.filesClient.updateFavorite = { _, _, _, _, _ in
                try await held()
                return favorite
            }
        },
    ])
    func editing(_ law: ChangeLaw<FavoriteEditFeature>) async {
        await law.check(FavoriteEditFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ChangeLaw<FavoritesFeature>(
            \.removeResponse, state: favorites(), path: [.removeButtonTapped(favorite)]
        ) { values, held in
            values.filesClient.removeFavorite = { _, _ in try await held() }
        },
        ChangeLaw<FavoritesFeature>(
            \.bulkRemoveResponse,
            state: favorites(),
            path: [.bulkRemoveButtonTapped, .bulkRemoveConfirmed],
            retry: [.itemSelectionToggled(favorite.id), .bulkRemoveButtonTapped, .bulkRemoveConfirmed],
            shows: L10n.Favorites.removeFailedNamed(favorite.displayName)
        ) { values, held in
            values.filesClient.removeFavorite = { _, _ in try await held() }
        },
    ])
    func removing(_ law: ChangeLaw<FavoritesFeature>) async {
        await law.check(FavoritesFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<FavoritesFeature>(
            \.favoritesResponse, state: favorites(), load: .refreshButtonTapped, keeps: { $0.favorites }
        ) { values, held in
            values.filesClient.favorites = { _ in
                try await held()
                return []
            }
        },
    ])
    func reloading(_ law: ReloadLaw<FavoritesFeature>) async {
        await law.check(FavoritesFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        StaleAnswerLaw<FavoriteSearchFeature>(
            \.fileSearchResponse,
            state: FavoriteSearchFeature.State(
                serverURL: TestHost.serverURL, cacheScope: "", favoritePaths: [TestFolder.docs]
            ),
            start: [.searchQueryChanged(SampleName.photos)],
            then: [.searchQueryChanged(SampleName.documents)]
        ) { values, held in
            values.filesClient.search = { _, _, term, _ in
                try await held()
                return [SearchResultItem(name: term, path: TestFolder.docs, kind: TestKind.text)]
            }
        },
    ])
    func typingOn(_ law: StaleAnswerLaw<FavoriteSearchFeature>) async {
        await law.check(FavoriteSearchFeature())
    }
}
