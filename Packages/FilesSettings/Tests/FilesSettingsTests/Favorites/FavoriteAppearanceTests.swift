@testable import FilesSettings
import Localization
import SwiftUI
import Testing
import TestUtils

struct FavoriteAppearanceTests {
    @Test("Only an unset or plain folder icon counts as the default folder", arguments: [
        (String?.none, true),
        ("outline:FolderIcon", true),
        ("solid:FolderIcon", false),
        ("outline:StarIcon", false),
    ])
    func folderDefault(token: String?, isDefault: Bool) {
        #expect(FavoriteIcon.isFolderDefault(token) == isDefault)
    }

    @Test("Icons without an outline are offered in Solid, or when already chosen")
    func outlineLeavesSolidOnlyIconsOut() {
        #expect(FavoriteIcon.names(isSolid: true, keeping: FavoriteIcon.fallbackName) == FavoriteIcon.names)
        #expect(!FavoriteIcon.names(isSolid: false, keeping: FavoriteIcon.fallbackName).contains("PhotoIcon"))
        #expect(FavoriteIcon.names(isSolid: false, keeping: "PhotoIcon").contains("PhotoIcon"))
    }

    @Test
    func favoriteColorResolvesPaletteEntriesAndArbitraryHex() {
        #expect(FavoriteColor.resolve(nil) == nil)
        #expect(FavoriteColor.resolve("") == nil)
        #expect(FavoriteColor.resolve("#009CFF") != nil) // palette, case insensitive
        #expect(FavoriteColor.resolve("#123456") != nil) // off palette but valid
        #expect(FavoriteColor.resolve("bogus") == nil)
    }

    @Test
    func colourNamesFollowALanguageSwitch() {
        func names(in language: String) -> [String] {
            LocalizationOverride.withLanguage(language) { FavoriteColor.palette.map(\.name) }
        }

        #expect(names(in: "en").first == "Red")
        #expect(names(in: "fr").first == "Rouge")
    }

    @Test
    func favoriteColorMatchesIsCaseInsensitiveAndOptionalAware() {
        #expect(FavoriteColor.matches(nil, nil))
        #expect(FavoriteColor.matches("#FF5E5A", "#ff5e5a"))
        #expect(!FavoriteColor.matches(nil, "#ff5e5a"))
        #expect(!FavoriteColor.matches("#ff5e5a", nil))
    }

    @Test
    func favoriteIconMapsHeroiconTokensToSymbolsAndParsesWeight() {
        #expect(FavoriteIcon.bareName("outline:StarIcon") == "StarIcon")
        #expect(FavoriteIcon.bareName("BriefcaseIcon") == "BriefcaseIcon")
        #expect(FavoriteIcon.bareName(nil) == nil)
        #expect(FavoriteIcon.isFilled("solid:StarIcon"))
        #expect(!FavoriteIcon.isFilled("outline:StarIcon"))
        #expect(!FavoriteIcon.isFilled("StarIcon"))
        #expect(FavoriteIcon.token(name: "StarIcon", filled: true) == "solid:StarIcon")
        #expect(FavoriteIcon.symbolName(for: "outline:FolderIcon") == TestValue.folder)
        #expect(FavoriteIcon.symbolName(for: "Unknown") == TestValue.starIcon) // fallback
    }
}
