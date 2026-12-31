import Foundation

/// Every `UserDefaults` key the app reads through `@AppStorage`, spelled once. Its own
/// package because the app target, every feature package and DesignSystem's haptics modifier
/// all need it.
///
/// These are lightweight per device UI preferences only. Anything the server owns, or that
/// must round trip through a reducer, belongs in TCA state, not here.
public enum AppStorageKeys {
    public static let appearanceMode = "appearanceMode"
    public static let hasSeenSplash = "hasSeenSplash"
    static let legacyAppearanceOverrideSet = "hasSetAppearanceOverride"
    static let legacyPrefersDarkMode = "prefersDarkMode"

    public static let dateDisplayFormat = "dateDisplayFormat"
    public static let includeTimeInDates = "includeTimeInDates"

    public static let thumbnailSize = "thumbnailSize"

    public static let renderHTMLPages = "renderHTMLPages"
    public static let renderMarkdownPages = "renderMarkdownPages"
    public static let openOfficeInEditor = "openOfficeInEditor"

    public static let hapticsEnabled = "hapticsEnabled"
    public static let showFilenameExtensions = "showFilenameExtensions"
    public static let showExtensionWhenRenaming = "showExtensionWhenRenaming"
    /// Whether the tab bar shows a text title under each icon. On by default.
    public static let showTabLabels = "showTabLabels"
    public static let keepClipboardAfterCopy = "keepClipboardAfterCopy"
    /// When on, a fully downloaded offline copy of a video/audio plays locally even while online,
    /// instead of streaming. Off means stream when online, use the local copy only when offline.
    public static let preferOfflineMedia = "preferOfflineMedia"

    /// Chosen UI language code (e.g. "fr", "zh-CN"). Empty string means follow the system
    /// language. Read by `LocalizationOverride` at launch and by the app root to rebind the locale.
    public static let appLanguage = "appLanguage"

    /// Per tab list/grid choice; the value is that tab's own `…ViewMode.rawValue`.
    public static let browseViewMode = "browseViewMode"
    static let favoritesViewMode = "favoritesViewMode"
    static let downloadsViewMode = "downloadsViewMode"

    public static let macSidebarCompact = "macSidebarCompact"
    public static let macSidebarWidth = "macSidebarWidth"
    public static let macSettingsPane = "macSettingsCategory"
    public static let defaultSortOption = "defaultSortOption"
    public static let defaultSortDirection = "defaultSortDirection"
    public static let isSupporter = "isSupporter"

    /// Preferences reset to their defaults on sign out, so a new session on this device starts
    /// clean instead of inheriting the previous account's view modes and display choices.
    /// Device level chrome the user sets for themselves, not per account (appearance, language,
    /// haptics), is deliberately left untouched.
    static let sessionScopedKeys: [String] = [
        browseViewMode, favoritesViewMode, downloadsViewMode,
        defaultSortOption, defaultSortDirection,
        thumbnailSize, showFilenameExtensions, showExtensionWhenRenaming, showTabLabels,
        renderHTMLPages, renderMarkdownPages, openOfficeInEditor,
        keepClipboardAfterCopy, preferOfflineMedia,
        dateDisplayFormat, includeTimeInDates,
    ]

    /// Clears every `sessionScopedKeys` entry so each `@AppStorage` falls back to its declared
    /// default. Called at sign out / session end alongside the cache clears.
    public static func resetSessionPreferences(in defaults: UserDefaults = .standard) {
        for key in sessionScopedKeys {
            defaults.removeObject(forKey: key)
        }
    }
}
