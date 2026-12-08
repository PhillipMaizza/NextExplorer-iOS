@testable import CoreModels
import Foundation
import Testing
import TestUtils

@Suite("Favorite")
struct FavoriteTests {
    private func makeFavorite(path: String, label: String?) -> Favorite {
        Favorite(
            id: "1",
            path: path,
            label: label,
            icon: TestValue.folder,
            color: nil,
            position: 0,
            createdAt: MockDate.date,
            updatedAt: MockDate.date
        )
    }

    @Test("happy path: displayName uses the custom label when present")
    func displayNameUsesLabel() {
        let favorite = makeFavorite(path: TestPath.homeDocs, label: "My Documents")
        #expect(favorite.displayName == "My Documents")
    }

    @Test("edge case: no label falls back to the last path component, or the whole path without a slash", arguments: [
        ("Home/Docs/Reports", TestFolder.reports),
        ("RootVolume", "RootVolume"),
    ])
    func displayNameFallsBackToThePath(path: String, name: String) {
        #expect(makeFavorite(path: path, label: nil).displayName == name)
    }

    @Test("decodes a full favorites row")
    func decodesFullRow() throws {
        let favorite = try CoreModelsFixture.favoriteFullRow.decode(Favorite.self)
        #expect(favorite.label == TestFolder.docs)
        #expect(favorite.color == "#FF0000")
        #expect(favorite.position == 2)
    }
}
