@testable import FilesFeature
import Localization
import Testing

struct FavoriteToggleTests {
    @Test(
        "A favorite offers removal, anything else offers adding",
        arguments: [
            (isFavorite: true, expected: FavoriteToggle.remove),
            (isFavorite: false, expected: FavoriteToggle.add),
        ]
    )
    func toggleFollowsFavoriteState(isFavorite: Bool, expected: FavoriteToggle) {
        #expect(FavoriteToggle(isFavorite: isFavorite) == expected)
    }

    @Test(
        "Every toggle has its own title and removal flag",
        arguments: [
            (toggle: FavoriteToggle.add, title: L10n.Browse.actionAddToFavorites, isRemoval: false),
            (toggle: FavoriteToggle.remove, title: L10n.Browse.actionRemoveFromFavorites, isRemoval: true),
        ]
    )
    func titleAndRemoval(toggle: FavoriteToggle, title: String, isRemoval: Bool) {
        #expect(toggle.title == title)
        #expect(toggle.isRemoval == isRemoval)
    }
}
