import CoreModels
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@MainActor
struct FavoritesTableStateTests: FavoritesTestSupport {
    private func state(searchQuery: String = "", isSelecting: Bool = false) -> FavoritesFeature.State {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [
            makeFavorite(id: "1", path: "/Cherry", position: 0),
            makeFavorite(id: "2", path: "/Apple", position: 1),
            makeFavorite(id: "3", path: "/Banana", position: 2),
        ]
        state.syncSearchPaths()
        state.search.searchQuery = searchQuery
        state.isSelecting = isSelecting
        return state
    }

    @Test
    func noHeaderOrderKeepsTheListsOwnOrderAndOneSortsIt() {
        let state = state()
        let shown = state.displayedFavorites

        #expect(state.ordered(shown, by: []).map(\.id) == ["1", "2", "3"])
        #expect(state.ordered(shown, by: [KeyPathComparator(\.path)]).map(\.id) == ["2", "3", "1"])
        #expect(state.ordered(shown, by: [KeyPathComparator(\.path, order: .reverse)]).map(\.id) == ["1", "3", "2"])
    }

    @Test(arguments: [
        ("", false, true, true),
        ("", false, false, false),
        ("app", false, true, false),
        ("", true, true, false),
    ])
    func dragReorderNeedsTheFullListNoSelectionAndNoHeaderOrder(
        query: String,
        isSelecting: Bool,
        hasNoHeaderOrder: Bool,
        expected: Bool
    ) {
        let order = hasNoHeaderOrder ? [] : [KeyPathComparator<Favorite>(\.path)]

        #expect(state(searchQuery: query, isSelecting: isSelecting).canReorder(under: order) == expected)
    }

    @Test
    func droppingMovesToTheTargetsSlotFromEitherDirection() throws {
        let state = state()

        let down = try #require(state.move(of: "1", onto: "3"))
        #expect(down.source == IndexSet(integer: 0))
        #expect(down.destination == 3)
        let up = try #require(state.move(of: "3", onto: "1"))
        #expect(up.source == IndexSet(integer: 2))
        #expect(up.destination == 0)
    }

    @Test
    func aDropThatCannotMoveAnythingIsIgnored() {
        let state = state()

        #expect(state.move(of: nil, onto: "1") == nil)
        #expect(state.move(of: "1", onto: "1") == nil)
        #expect(state.move(of: "missing", onto: "1") == nil)
        #expect(state.move(of: "1", onto: "missing") == nil)
        #expect(self.state(searchQuery: "a").move(of: "1", onto: "2") == nil)
        #expect(self.state(isSelecting: true).move(of: "1", onto: "2") == nil)
    }
}
