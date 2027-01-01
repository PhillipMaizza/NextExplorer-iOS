@testable import AppStorageKeys
import Foundation
import Testing

/// The key strings are a storage contract: changing one silently orphans every existing
/// user's saved preference. This pins them so a rename can't happen by accident.
@Suite("AppStorageKeys")
struct AppStorageKeysTests {
    @Test func keysMatchTheirPersistedStrings() {
        #expect(AppStorageKeys.appearanceMode == "appearanceMode")
        #expect(AppStorageKeys.legacyAppearanceOverrideSet == "hasSetAppearanceOverride")
        #expect(AppStorageKeys.legacyPrefersDarkMode == "prefersDarkMode")
        #expect(AppStorageKeys.dateDisplayFormat == "dateDisplayFormat")
        #expect(AppStorageKeys.includeTimeInDates == "includeTimeInDates")
        #expect(AppStorageKeys.thumbnailSize == "thumbnailSize")
        #expect(AppStorageKeys.renderHTMLPages == "renderHTMLPages")
        #expect(AppStorageKeys.renderMarkdownPages == "renderMarkdownPages")
        #expect(AppStorageKeys.openOfficeInEditor == "openOfficeInEditor")
        #expect(AppStorageKeys.hapticsEnabled == "hapticsEnabled")
        #expect(AppStorageKeys.showFilenameExtensions == "showFilenameExtensions")
        #expect(AppStorageKeys.showExtensionWhenRenaming == "showExtensionWhenRenaming")
        #expect(AppStorageKeys.keepClipboardAfterCopy == "keepClipboardAfterCopy")
        #expect(AppStorageKeys.browseViewMode == "browseViewMode")
        #expect(AppStorageKeys.favoritesViewMode == "favoritesViewMode")
        #expect(AppStorageKeys.downloadsViewMode == "downloadsViewMode")
        #expect(AppStorageKeys.showTabLabels == "showTabLabels")
        #expect(AppStorageKeys.preferOfflineMedia == "preferOfflineMedia")
        #expect(AppStorageKeys.appLanguage == "appLanguage")
        #expect(AppStorageKeys.macSidebarCompact == "macSidebarCompact")
        #expect(AppStorageKeys.macSidebarWidth == "macSidebarWidth")
        #expect(AppStorageKeys.macSettingsPane == "macSettingsCategory")
        #expect(AppStorageKeys.defaultSortOption == "defaultSortOption")
        #expect(AppStorageKeys.defaultSortDirection == "defaultSortDirection")
    }

    @Test("Signing out puts every account level preference back to its default for the next account")
    func signOutResetsAccountPreferences() throws {
        let suite = "AppStorageKeysTests.signOutResetsAccountPreferences"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for key in Self.accountLevelKeys {
            defaults.set(true, forKey: key)
        }

        AppStorageKeys.resetSessionPreferences(in: defaults)

        #expect(Self.accountLevelKeys.allSatisfy { defaults.object(forKey: $0) == nil })
    }

    @Test("Signing out leaves the device level choices alone")
    func signOutKeepsDeviceChoices() throws {
        let suite = "AppStorageKeysTests.signOutKeepsDeviceChoices"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for key in Self.deviceLevelKeys {
            defaults.set(true, forKey: key)
        }

        AppStorageKeys.resetSessionPreferences(in: defaults)

        #expect(Self.deviceLevelKeys.allSatisfy { defaults.object(forKey: $0) != nil })
    }

    private static let accountLevelKeys = [
        AppStorageKeys.browseViewMode, AppStorageKeys.favoritesViewMode, AppStorageKeys.downloadsViewMode,
        AppStorageKeys.defaultSortOption, AppStorageKeys.defaultSortDirection, AppStorageKeys.thumbnailSize,
        AppStorageKeys.showFilenameExtensions, AppStorageKeys.showExtensionWhenRenaming, AppStorageKeys.showTabLabels,
        AppStorageKeys.renderHTMLPages,
        AppStorageKeys.renderMarkdownPages, AppStorageKeys.openOfficeInEditor, AppStorageKeys.keepClipboardAfterCopy,
        AppStorageKeys.preferOfflineMedia, AppStorageKeys.dateDisplayFormat, AppStorageKeys.includeTimeInDates,
    ]

    private static let deviceLevelKeys = [
        AppStorageKeys.appearanceMode, AppStorageKeys.hapticsEnabled,
        AppStorageKeys.appLanguage, AppStorageKeys.macSidebarCompact, AppStorageKeys.macSidebarWidth,
        AppStorageKeys.macSettingsPane,
    ]
}
