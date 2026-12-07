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
}
