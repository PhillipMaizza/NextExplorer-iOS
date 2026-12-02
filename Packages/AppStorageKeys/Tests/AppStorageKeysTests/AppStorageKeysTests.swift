@testable import AppStorageKeys
import Foundation
import Testing

/// The key strings are a storage contract: changing one silently orphans every existing
/// user's saved preference. This pins them so a rename can't happen by accident.
@Suite("AppStorageKeys")
struct AppStorageKeysTests {
    @Test func keysMatchTheirPersistedStrings() {
        #expect(AppStorageKeys.appearanceOverrideSet == "hasSetAppearanceOverride")
        #expect(AppStorageKeys.prefersDarkMode == "prefersDarkMode")
        #expect(AppStorageKeys.dateDisplayFormat == "dateDisplayFormat")
        #expect(AppStorageKeys.includeTimeInDates == "includeTimeInDates")
        #expect(AppStorageKeys.thumbnailSize == "thumbnailSize")
        #expect(AppStorageKeys.renderHTMLPages == "renderHTMLPages")
        #expect(AppStorageKeys.renderMarkdownPages == "renderMarkdownPages")
        #expect(AppStorageKeys.openOfficeInEditor == "openOfficeInEditor")
        #expect(AppStorageKeys.hapticsEnabled == "hapticsEnabled")
        #expect(AppStorageKeys.showFilenameExtensions == "showFilenameExtensions")
        #expect(AppStorageKeys.keepClipboardAfterCopy == "keepClipboardAfterCopy")
        #expect(AppStorageKeys.browseViewMode == "browseViewMode")
        #expect(AppStorageKeys.favoritesViewMode == "favoritesViewMode")
        #expect(AppStorageKeys.downloadsViewMode == "downloadsViewMode")
    }

    @Test("Signing out puts the ONLYOFFICE switch back to its default for the next account")
    func signOutResetsTheOfficeSwitch() throws {
        let suite = "AppStorageKeysTests.signOutResetsTheOfficeSwitch"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(false, forKey: AppStorageKeys.openOfficeInEditor)

        AppStorageKeys.resetSessionPreferences(in: defaults)

        #expect(defaults.object(forKey: AppStorageKeys.openOfficeInEditor) == nil)
    }
}
