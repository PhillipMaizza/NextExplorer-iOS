import Foundation
import os

/// Runtime language override backing the in app language switch. `apply(_:)` points every `tr()`
/// lookup at the chosen language's compiled `.lproj` inside this package's bundle; with no override
/// (or an unknown code) it falls back to `.module`, i.e. the system resolved language. Generated
/// `L10n.swift` reads `bundle`/`locale` here.
public enum LocalizationOverride {
    private struct Language {
        let code: String
        let name: String
        let region: String

        init(_ code: String, _ name: String, _ region: String) {
            self.code = code
            self.name = name
            self.region = region
        }
    }

    private static let languages: [Language] = [
        Language("en", "English", "US"),
        Language("ar", "العربية", "SA"),
        Language("cs", "Čeština", "CZ"),
        Language("da", "Dansk", "DK"),
        Language("de", "Deutsch", "DE"),
        Language("el", "Ελληνικά", "GR"),
        Language("es", "Español", "ES"),
        Language("fi", "Suomi", "FI"),
        Language("fr", "Français", "FR"),
        Language("he", "עברית", "IL"),
        Language("hi", "हिन्दी", "IN"),
        Language("hu", "Magyar", "HU"),
        Language("id", "Bahasa Indonesia", "ID"),
        Language("it", "Italiano", "IT"),
        Language("ja", "日本語", "JP"),
        Language("ko", "한국어", "KR"),
        Language("nb", "Norsk bokmål", "NO"),
        Language("nl", "Nederlands", "NL"),
        Language("pl", "Polski", "PL"),
        Language("pt", "Português (Portugal)", "PT"),
        Language("pt-BR", "Português (Brasil)", "BR"),
        Language("ro", "Română", "RO"),
        Language("ru", "Русский", "RU"),
        Language("sv", "Svenska", "SE"),
        Language("th", "ไทย", "TH"),
        Language("tr", "Türkçe", "TR"),
        Language("uk", "Українська", "UA"),
        Language("vi", "Tiếng Việt", "VN"),
        Language("zh-CN", "简体中文", "CN"),
        Language("zh-TW", "繁體中文", "TW"),
    ]

    public static let supportedLanguages = languages.map(\.code)

    public static let displayNames = Dictionary(uniqueKeysWithValues: languages.map { ($0.code, $0.name) })

    public static func displayName(for code: String) -> String {
        displayNames[code] ?? code
    }

    static let flagRegions = Dictionary(uniqueKeysWithValues: languages.map { ($0.code, $0.region) })

    public static var systemLanguage: String {
        Bundle.preferredLocalizations(from: supportedLanguages, forPreferences: Locale.preferredLanguages)
            .first ?? supportedLanguages[0]
    }

    public static func flag(for code: String) -> String? {
        guard let region = flagRegions[code] else { return nil }
        let indicatorOffset: UInt32 = 0x1F1E6 - 0x41
        return String(String.UnicodeScalarView(region.unicodeScalars.compactMap {
            UnicodeScalar(indicatorOffset + $0.value)
        }))
    }

    private struct Override {
        var bundle: Bundle?
        var locale: Locale?
    }

    /// `tr()` reads this on every string lookup and it is written only on a language switch, so an
    /// unfair lock keeps the hot read path close to free while staying correct if a lookup ever
    /// races the switch.
    private static let state = OSAllocatedUnfairLock(initialState: Override())

    /// A language that applies to the current task only, so a test or a one off formatting can read
    /// another language without touching the process wide choice other work is using.
    @TaskLocal private static var scopedLanguage: String?

    /// Runs `operation` with every lookup on this task resolved in `language`.
    public static func withLanguage<T>(_ language: String, operation: () throws -> T) rethrows -> T {
        try $scopedLanguage.withValue(language, operation: operation)
    }

    private static func resources(for language: String) -> Override? {
        guard let path = Bundle.module.path(forResource: language, ofType: "lproj"),
              let resolved = Bundle(path: path)
        else {
            return nil
        }
        return Override(bundle: resolved, locale: Locale(identifier: language))
    }

    /// Bundle every `tr()` lookup resolves through. The chosen language's `.lproj`, or `.module`.
    public static var bundle: Bundle {
        if let scopedLanguage, let scoped = resources(for: scopedLanguage) {
            return scoped.bundle ?? .module
        }
        return (state.withLock { $0.bundle }) ?? .module
    }

    /// Locale used to format interpolated numbers/dates in `tr(_:_ :)`. Follows the override so a
    /// switched language also formats its arguments in that locale, not the device's.
    public static var locale: Locale {
        if let scopedLanguage, let scoped = resources(for: scopedLanguage) {
            return scoped.locale ?? .current
        }
        return (state.withLock { $0.locale }) ?? .current
    }

    /// Point lookups at `language`'s compiled resources. `nil`, `"en"` with no bundle, or an
    /// unknown code clears the override (system language). Safe to call from any thread; the caller
    /// is responsible for refreshing the UI (the app rebinds `\.locale` at its root).
    public static func apply(_ language: String?) {
        guard let language, let resolved = resources(for: language) else {
            state.withLock { $0 = Override() }
            return
        }
        state.withLock { $0 = resolved }
    }

    /// Whether a language reads right to left, so the UI can flip `\.layoutDirection`. Arabic (`ar`)
    /// is the shipped RTL language; the same path serves any RTL language added later.
    public static func isRTL(_ language: String) -> Bool {
        Locale.Language(identifier: language).characterDirection == .rightToLeft
    }

    /// Whether the UI lays out right to left: the language picked inside the app, else the language
    /// the system resolved for the app. Without the system fallback an Arabic or Hebrew phone with
    /// no in app choice would come out left to right.
    public static func usesRightToLeftLayout(
        selectedLanguage: String?,
        systemLanguage: String? = Bundle.main.preferredLocalizations.first
    ) -> Bool {
        guard let language = selectedLanguage ?? systemLanguage else {
            return false
        }
        return isRTL(language)
    }
}
